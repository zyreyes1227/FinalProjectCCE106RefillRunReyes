import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'data.dart';

String pdfPeso(num n) => 'PHP ${NumberFormat('#,##0').format(n)}';

Future<void> exportBillPdf({
  required String period,
  required Map<String, List<Req>> byDept,
  required List<Req> done,
}) async {
  final doc = pw.Document();
  final total = done.fold<int>(0, (a, r) => a + r.total);
  final sorted = [...done]..sort((a, b) => a.doneAt.compareTo(b.doneAt));
  final fmt = DateFormat('MMM d, y h:mm a');
  final head = pw.TextStyle(
    fontWeight: pw.FontWeight.bold,
    color: PdfColors.white,
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (ctx) => [
        pw.Text(
          'RefillRun - Billing Statement',
          style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 8),
        pw.Text('Building: Sampaguita Tower'),
        pw.Text('Service provider: BlueDrop Water Station'),
        pw.Text('Period: $period'),
        pw.Text('Generated: ${fmt.format(DateTime.now())}'),
        pw.SizedBox(height: 18),
        pw.Text(
          'Summary by department',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 6),
        pw.TableHelper.fromTextArray(
          headers: ['Department', 'Completed', 'Total'],
          data: [
            for (final e in byDept.entries)
              [
                e.key,
                '${e.value.length}',
                pdfPeso(e.value.fold<int>(0, (a, r) => a + r.total)),
              ],
            ['TOTAL BILL', '${done.length}', pdfPeso(total)],
          ],
          headerStyle: head,
          headerDecoration: const pw.BoxDecoration(color: PdfColors.blue700),
          cellAlignments: {
            0: pw.Alignment.centerLeft,
            1: pw.Alignment.center,
            2: pw.Alignment.centerRight,
          },
        ),
        pw.SizedBox(height: 22),
        pw.Text(
          'Completed requests',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 6),
        if (sorted.isEmpty)
          pw.Text('No completed requests in this period.')
        else
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Department', 'Service', 'Location', 'Amount'],
            data: [
              for (final r in sorted)
                [
                  fmt.format(r.doneAt),
                  r.department,
                  r.summary.replaceAll('×', 'x'),
                  'Floor ${r.floor}, ${r.room}',
                  pdfPeso(r.total),
                ],
            ],
            headerStyle: head,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue700),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignments: {4: pw.Alignment.centerRight},
          ),
      ],
    ),
  );

  final name =
      'RefillRun_Bill_${period.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.pdf';
  await Printing.layoutPdf(onLayout: (_) async => doc.save(), name: name);
}
