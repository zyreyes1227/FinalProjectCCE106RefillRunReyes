import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'cloudinary_config.dart';

const adminEmail = 'z.reyes.556035@umindanao.edu.ph';

const staffEmail = 'zyramayreyes12@gmail.com';

String roleFor(String email) {
  final e = email.trim().toLowerCase();
  if (e == adminEmail) return 'admin';
  if (e == staffEmail) return 'staff';
  return 'user';
}

const departments = ['Accounting', 'Human Resources', 'IT', 'Administration'];

String errMsg(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Wrong email or password.';
      case 'email-already-in-use':
        return 'This email is already used.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      case 'invalid-email':
        return 'Email is not valid.';
      case 'network-request-failed':
        return 'No internet connection.';
    }
    return e.message ?? 'Something went wrong.';
  }
  if (e is FirebaseException) return e.message ?? 'Database error.';
  return e.toString().replaceFirst('Exception: ', '');
}

class AppUser {
  final String uid, name, department, email, role;
  AppUser(this.uid, this.name, this.department, this.email, this.role);
  factory AppUser.fromMap(String id, Map<String, dynamic> m) => AppUser(
    id,
    m['name'] ?? '',
    m['department'] ?? '',
    m['email'] ?? '',
    m['role'] ?? 'user',
  );
}

class Service {
  final String id, name, desc, icon;
  final int price, sort;
  Service(this.id, this.name, this.desc, this.price, this.icon, this.sort);
  factory Service.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data()!;
    return Service(
      d.id,
      m['name'] ?? '',
      m['desc'] ?? '',
      (m['price'] as num? ?? 0).toInt(),
      m['icon'] ?? 'drop',
      (m['sort'] as num? ?? 0).toInt(),
    );
  }
}

class OrderItem {
  final String serviceId, name;
  final int price, qty;
  OrderItem({
    required this.serviceId,
    required this.name,
    required this.price,
    required this.qty,
  });
  Map<String, dynamic> toMap() => {
    'serviceId': serviceId,
    'name': name,
    'price': price,
    'qty': qty,
  };
  factory OrderItem.fromMap(Map<String, dynamic> m) => OrderItem(
    serviceId: m['serviceId'] ?? '',
    name: m['name'] ?? '',
    price: (m['price'] as num? ?? 0).toInt(),
    qty: (m['qty'] as num? ?? 1).toInt(),
  );
}

class Req {
  final String id, uid, department, room, note, status;
  final int floor, total;
  final List<OrderItem> items;
  final DateTime scheduled, createdAt;
  final DateTime? completedAt;
  final int? rating;
  final String feedback;
  final bool hasProof;
  Req({
    required this.id,
    required this.uid,
    required this.department,
    required this.room,
    required this.note,
    required this.status,
    required this.floor,
    required this.total,
    required this.items,
    required this.scheduled,
    required this.createdAt,
    this.completedAt,
    this.rating,
    this.feedback = '',
    this.hasProof = false,
  });

  String get summary => items.map((i) => '${i.qty}× ${i.name}').join(', ');
  DateTime get doneAt => completedAt ?? createdAt;
  double get progress =>
      status == 'Done' ? 1 : (status == 'On the way' ? 0.66 : 0.33);

  factory Req.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data()!;
    DateTime t(dynamic x) => x is Timestamp ? x.toDate() : DateTime.now();
    return Req(
      id: d.id,
      uid: m['uid'] ?? '',
      department: m['department'] ?? '',
      room: m['room'] ?? '',
      note: m['note'] ?? '',
      status: m['status'] ?? 'Received',
      floor: (m['floor'] as num? ?? 1).toInt(),
      total: (m['total'] as num? ?? 0).toInt(),
      items: ((m['items'] as List?) ?? [])
          .map((e) => OrderItem.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      scheduled: t(m['scheduled']),
      createdAt: t(m['createdAt']),
      completedAt: m['completedAt'] is Timestamp
          ? (m['completedAt'] as Timestamp).toDate()
          : null,
      rating: (m['rating'] as num?)?.toInt(),
      feedback: m['feedback'] ?? '',
      hasProof: m['hasProof'] == true,
    );
  }
}

List<Req> monthDone(List<Req> l) {
  final n = DateTime.now();
  return l
      .where(
        (r) =>
            r.status == 'Done' &&
            r.doneAt.year == n.year &&
            r.doneAt.month == n.month,
      )
      .toList();
}

class AppState extends ChangeNotifier {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  User? user;
  AppUser? profile;
  bool ready = false, profileReady = false, busy = false, notify = true;
  StreamSubscription? _a, _p;

  AppState() {
    _a = _auth.authStateChanges().listen((u) {
      user = u;
      _p?.cancel();
      if (u == null) {
        profile = null;
        profileReady = true;
        ready = true;
        notifyListeners();
        return;
      }
      profileReady = false;
      ready = true;
      notifyListeners();
      _p = _db
          .collection('users')
          .doc(u.uid)
          .snapshots()
          .listen(
            (d) {
              profile = d.exists ? AppUser.fromMap(d.id, d.data()!) : null;
              profileReady = true;
              notifyListeners();
            },
            onError: (_) {
              profile = null;
              profileReady = true;
              notifyListeners();
            },
          );
    });
  }

  @override
  void dispose() {
    _a?.cancel();
    _p?.cancel();
    super.dispose();
  }

  void setNotify(bool v) {
    notify = v;
    notifyListeners();
  }

  // ---------- Auth ----------
  Future<void> login(String email, String pw) async {
    busy = true;
    notifyListeners();
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim(), password: pw);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> signUp(String name, String dept, String email, String pw) async {
    if (roleFor(email) != 'user') {
      throw Exception('This account must use Continue with Google.');
    }
    busy = true;
    notifyListeners();
    try {
      final c = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: pw,
      );
      await _db.collection('users').doc(c.user!.uid).set({
        'name': name,
        'department': dept,
        'email': email.trim(),
        'role': roleFor(email),
      });
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> google() async {
    final g = await GoogleSignIn().signIn();
    if (g == null) return;
    final a = await g.authentication;
    final cred = GoogleAuthProvider.credential(
      accessToken: a.accessToken,
      idToken: a.idToken,
    );
    final res = await _auth.signInWithCredential(cred);
    final u = res.user!;
    final role = roleFor(u.email ?? '');
    if (role != 'user') {
      final ref = _db.collection('users').doc(u.uid);
      if (!(await ref.get()).exists) {
        await ref.set({
          'name': u.displayName ?? (role == 'admin' ? 'Admin' : 'Staff'),
          'department': role == 'admin'
              ? 'Administration'
              : 'BlueDrop Water Station',
          'email': u.email ?? '',
          'role': role,
        });
      }
    }
  }

  Future<void> completeProfile(String name, String dept) async {
    final u = _auth.currentUser!;
    await _db.collection('users').doc(u.uid).set({
      'name': name,
      'department': dept,
      'email': u.email ?? '',
      'role': roleFor(u.email ?? ''),
    });
  }

  Future<void> logout() async {
    await _auth.signOut();
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
  }

  // ---------- Services ----------
  Stream<List<Service>> services() => _db
      .collection('services')
      .orderBy('sort')
      .snapshots()
      .map((q) => q.docs.map(Service.fromDoc).toList());

  static const defaultServices = [
    {
      'id': 'refill',
      'name': 'Gallon refill',
      'desc': 'Per gallon, delivered free',
      'price': 25,
      'icon': 'drop',
    },
    {
      'id': 'newgallon',
      'name': 'New gallon container',
      'desc': 'Empty gallon with cap',
      'price': 200,
      'icon': 'container',
    },
    {
      'id': 'faucet',
      'name': 'Faucet repair',
      'desc': 'Fix drips and loose taps',
      'price': 250,
      'icon': 'wrench',
    },
    {
      'id': 'cleaning',
      'name': 'Dispenser cleaning',
      'desc': 'Full sanitizing',
      'price': 250,
      'icon': 'clean',
    },
    {
      'id': 'leak',
      'name': 'Leak check',
      'desc': 'Pipe and fixture inspection',
      'price': 350,
      'icon': 'search',
    },
    {
      'id': 'filter',
      'name': 'Filter replacement',
      'desc': 'New water filter cartridge',
      'price': 450,
      'icon': 'filter',
    },
    {
      'id': 'dispenser',
      'name': 'Dispenser repair',
      'desc': 'Fix cooling or heating problems',
      'price': 300,
      'icon': 'tools',
    },
    {
      'id': 'flush',
      'name': 'Toilet flush repair',
      'desc': 'Fix a weak or running flush',
      'price': 280,
      'icon': 'plumbing',
    },
    {
      'id': 'drain',
      'name': 'Drain unclogging',
      'desc': 'Clear blocked sink or drain',
      'price': 350,
      'icon': 'drain',
    },
    {
      'id': 'tank',
      'name': 'Water tank cleaning',
      'desc': 'Clean and disinfect the tank',
      'price': 1200,
      'icon': 'tank',
    },
  ];

  // Adds only the services that are missing. Returns how many were added.
  Future<int> seedServices() async {
    final have = (await _db.collection('services').get()).docs
        .map((d) => d.id)
        .toSet();
    final b = _db.batch();
    var sort = have.length;
    var added = 0;
    for (final d in defaultServices) {
      if (have.contains(d['id'])) continue;
      b.set(_db.collection('services').doc(d['id'] as String), {
        'name': d['name'],
        'desc': d['desc'],
        'price': d['price'],
        'icon': d['icon'],
        'sort': sort++,
      });
      added++;
    }
    if (added > 0) await b.commit();
    return added;
  }

  Future<List<String>> saveServices(
    List<Map<String, dynamic>> rows,
    List<String> deleted,
  ) async {
    if (rows.isEmpty && deleted.isEmpty) return const [];

    final collection = _db.collection('services');
    final batch = _db.batch();
    final savedIds = <String>[];
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final id = row['id'] as String?;
      final ref = id == null ? collection.doc() : collection.doc(id);
      savedIds.add(ref.id);
      batch.set(ref, {
        'name': row['name'],
        'desc': row['desc'],
        'price': row['price'],
        'icon': row['icon'],
        'sort': i,
      });
    }
    for (final id in deleted) {
      batch.delete(collection.doc(id));
    }
    await batch.commit();
    return savedIds;
  }

  Future<void> setPrice(String id, int price) =>
      _db.collection('services').doc(id).update({'price': price});

  // ---------- Requests ----------
  List<Req> _reqs(QuerySnapshot<Map<String, dynamic>> q) {
    final l = q.docs.map(Req.fromDoc).toList();
    l.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return l;
  }

  Stream<List<Req>> requestsFor(String dept) => _db
      .collection('requests')
      .where('department', isEqualTo: dept)
      .snapshots()
      .map(_reqs);

  Stream<List<Req>> allRequests() =>
      _db.collection('requests').snapshots().map(_reqs);

  Future<void> submitRequest(
    int floor,
    String room,
    List<OrderItem> items,
    DateTime when,
    String note,
  ) {
    final total = items.fold<int>(0, (s, i) => s + i.price * i.qty);
    return _db.collection('requests').add({
      'uid': user!.uid,
      'department': profile!.department,
      'floor': floor,
      'room': room,
      'items': items.map((i) => i.toMap()).toList(),
      'total': total,
      'scheduled': Timestamp.fromDate(when),
      'note': note,
      'status': 'Received',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setStatus(String id, String status) {
    final data = <String, dynamic>{'status': status};
    if (status == 'Done') data['completedAt'] = FieldValue.serverTimestamp();
    return _db.collection('requests').doc(id).update(data);
  }

  Future<String> _uploadToCloudinary(Uint8List bytes, String id) async {
    final cloudName = cloudinaryCloudName.trim();
    if (cloudName.isEmpty || cloudName == 'YOUR_CLOUD_NAME') {
      throw StateError(
        'Set your Cloudinary cloud name in cloudinary_config.dart.',
      );
    }

    final request =
        http.MultipartRequest(
            'POST',
            Uri.https('api.cloudinary.com', '/v1_1/$cloudName/image/upload'),
          )
          ..fields['upload_preset'] = cloudinaryUploadPreset
          ..fields['folder'] = 'refillrun/proofs'
          ..files.add(
            http.MultipartFile.fromBytes('file', bytes, filename: '$id.jpg'),
          );
    final response = await request.send();
    final body = await response.stream.bytesToString();

    Object? payload;
    try {
      payload = jsonDecode(body);
    } on FormatException {
      if (response.statusCode != 200) {
        throw Exception(
          'Photo upload failed (HTTP ${response.statusCode}). '
          'Check your Cloudinary cloud name and upload preset.',
        );
      }
      rethrow;
    }
    if (response.statusCode != 200) {
      final error = payload is Map ? payload['error'] : null;
      final message = error is Map ? error['message'] : null;
      throw Exception(
        message is String && message.isNotEmpty
            ? 'Photo upload failed: $message'
            : 'Photo upload failed (HTTP ${response.statusCode}). '
                  'Check your Cloudinary cloud name and upload preset.',
      );
    }
    if (payload is! Map || payload['secure_url'] is! String) {
      throw const FormatException('Cloudinary returned no secure image URL.');
    }
    final url = payload['secure_url'] as String;
    if (!url.startsWith('https://res.cloudinary.com/')) {
      throw const FormatException('Cloudinary returned an invalid image URL.');
    }
    return url;
  }

  Future<void> completeWithProof(String id, Uint8List bytes) async {
    final url = await _uploadToCloudinary(bytes, id);
    await _db.collection('proofs').doc(id).set({
      'url': url,
      'by': user!.uid,
      'at': FieldValue.serverTimestamp(),
    });
    await _db.collection('requests').doc(id).update({
      'status': 'Done',
      'completedAt': FieldValue.serverTimestamp(),
      'hasProof': true,
    });
  }

  Future<String?> proofImage(String id) async {
    final doc = await _db.collection('proofs').doc(id).get();
    return doc.data()?['url'] as String?;
  }

  Future<void> rate(String id, int stars, String feedback) {
    if (stars < 1 || stars > 5) {
      throw ArgumentError.value(stars, 'stars', 'Must be between 1 and 5.');
    }
    return _db.collection('requests').doc(id).update({
      'rating': stars,
      'feedback': feedback,
      'ratedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------- Users (admin) ----------
  Stream<List<AppUser>> allUsers() => _db
      .collection('users')
      .where('role', whereIn: ['user', 'staff'])
      .snapshots()
      .map((q) => q.docs.map((d) => AppUser.fromMap(d.id, d.data())).toList());

  Stream<List<AppUser>> deptUsers() => _db
      .collection('users')
      .where('role', isEqualTo: 'user')
      .snapshots()
      .map((q) => q.docs.map((d) => AppUser.fromMap(d.id, d.data())).toList());

  Future<void> addUser(
    String name,
    String dept,
    String email,
    String pw, {
    String role = 'user',
  }) async {
    FirebaseApp app;
    try {
      app = Firebase.app('secondary');
    } catch (_) {
      app = await Firebase.initializeApp(
        name: 'secondary',
        options: Firebase.app().options,
      );
    }
    final sec = FirebaseAuth.instanceFor(app: app);
    final c = await sec.createUserWithEmailAndPassword(
      email: email.trim(),
      password: pw,
    );
    await _db.collection('users').doc(c.user!.uid).set({
      'name': name,
      'department': dept,
      'email': email.trim(),
      'role': role,
    });
    await sec.signOut();
  }
}
