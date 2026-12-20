import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data.dart';
import 'widgets.dart';

class Splash extends StatelessWidget {
  const Splash({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: kPrimary,
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: Colors.white,
            child: Icon(Icons.water_drop, color: kPrimary, size: 36),
          ),
          SizedBox(height: 14),
          Text(
            'RefillRun',
            style: TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Water refills and repairs, one tap away',
            style: TextStyle(color: Colors.white70),
          ),
          SizedBox(height: 24),
          SizedBox(
            width: 100,
            child: LinearProgressIndicator(
              color: Colors.white,
              backgroundColor: Colors.white24,
            ),
          ),
        ],
      ),
    ),
  );
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool login = true, loading = false, hide = true;
  String? error;
  String dept = departments.first;
  final nameC = TextEditingController();
  final emailC = TextEditingController();
  final passC = TextEditingController();

  @override
  void dispose() {
    nameC.dispose();
    emailC.dispose();
    passC.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() job) async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await job();
    } catch (e) {
      if (mounted) setState(() => error = errMsg(e));
    }
    if (mounted) setState(() => loading = false);
  }

  void submit() {
    final email = emailC.text.trim(), pass = passC.text;
    if (!login && nameC.text.trim().isEmpty) {
      setState(() => error = 'Please type your full name.');
      return;
    }
    if (!email.contains('@')) {
      setState(() => error = 'Please type a valid email.');
      return;
    }
    if (pass.length < 6) {
      setState(() => error = 'Password needs at least 6 characters.');
      return;
    }
    final app = context.read<AppState>();
    if (login) {
      run(() => app.login(email, pass));
    } else {
      run(() => app.signUp(nameC.text.trim(), dept, email, pass));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: CircleAvatar(
                      radius: 32,
                      backgroundColor: kPrimary,
                      child: Icon(
                        Icons.water_drop,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'RefillRun',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    login
                        ? 'Welcome back! Log in to continue.'
                        : 'Create your department account.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.appMuted, fontSize: 15),
                  ),
                  const SizedBox(height: 28),
                  if (!login) ...[
                    TextField(
                      controller: nameC,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Full name'),
                    ),
                    const SizedBox(height: 12),
                    deptDropdown(dept, (v) => setState(() => dept = v)),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: emailC,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passC,
                    obscureText: hide,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => loading ? null : submit(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      suffixIcon: IconButton(
                        icon: Icon(
                          hide ? Icons.visibility_off : Icons.visibility,
                        ),
                        onPressed: () => setState(() => hide = !hide),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (error != null) ErrorBox(error!),
                  FilledButton(
                    onPressed: loading ? null : submit,
                    child: loading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Text(login ? 'Log in' : 'Create account'),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Row(
                      children: [
                        Expanded(child: Divider()),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'or',
                            style: TextStyle(color: context.appMuted),
                          ),
                        ),
                        Expanded(child: Divider()),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: loading
                        ? null
                        : () => run(() => context.read<AppState>().google()),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'G',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF4285F4),
                          ),
                        ),
                        SizedBox(width: 12),
                        Text('Continue with Google'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: loading
                        ? null
                        : () => setState(() {
                            login = !login;
                            error = null;
                          }),
                    child: Text(
                      login
                          ? 'New here? Create an account'
                          : 'Already have an account? Log in',
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Shown when someone signed in with Google but has no department yet.
class CompleteProfile extends StatefulWidget {
  const CompleteProfile({super.key});
  @override
  State<CompleteProfile> createState() => _CompleteProfileState();
}

class _CompleteProfileState extends State<CompleteProfile> {
  late final TextEditingController nameC;
  String dept = departments.first;
  bool saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    nameC = TextEditingController(
      text: context.read<AppState>().user?.displayName ?? '',
    );
  }

  @override
  void dispose() {
    nameC.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (nameC.text.trim().isEmpty) {
      setState(() => error = 'Please type your full name.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await context.read<AppState>().completeProfile(nameC.text.trim(), dept);
    } catch (e) {
      if (mounted) setState(() => error = errMsg(e));
    }
    if (mounted) setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 24),
          const Text(
            'One last step',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Tell us your name and your department.',
            style: TextStyle(color: context.appMuted, fontSize: 15),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: nameC,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Full name'),
          ),
          const SizedBox(height: 12),
          deptDropdown(dept, (v) => setState(() => dept = v)),
          const SizedBox(height: 16),
          if (error != null) ErrorBox(error!),
          FilledButton(
            onPressed: saving ? null : save,
            child: const Text('Continue'),
          ),
          TextButton(
            onPressed: () => context.read<AppState>().logout(),
            child: const Text('Use a different account'),
          ),
        ],
      ),
    ),
  );
}
