import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'state.dart';

/// A simple collection receipt (A6-ish), printed through the system dialog —
/// a paired Bluetooth thermal printer shows up there like any other printer.
Future<Uint8List> buildReceipt(Stop s, String driverName) async {
  final doc = pw.Document();
  final now = DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat(80 * PdfPageFormat.mm, 200 * PdfPageFormat.mm, marginAll: 6 * PdfPageFormat.mm),
    build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Center(child: pw.Text('MASAR', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold))),
      pw.Center(child: pw.Text(S.t('receipt'), style: const pw.TextStyle(fontSize: 11))),
      pw.SizedBox(height: 6),
      pw.Divider(),
      pw.Text('${S.t('lb_date')}: ${now.year}-${two(now.month)}-${two(now.day)} ${two(now.hour)}:${two(now.minute)}'),
      pw.Text('${S.t('lb_customer')}: ${s.customer}'),
      pw.Text('DN: ${s.dn}'),
      pw.Text('${S.t('driver')}: $driverName'),
      pw.Divider(),
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text(S.t('cash')),
        pw.Text('${s.cashCollected.round()} ${S.t('egp')}', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
      ]),
      pw.Divider(),
      pw.Center(child: pw.Text('Thank you', style: const pw.TextStyle(fontSize: 10))),
    ]),
  ));
  return doc.save();
}

Future<void> printReceipt(Stop s, String driverName) async {
  final bytes = await buildReceipt(s, driverName);
  await Printing.layoutPdf(onLayout: (_) async => bytes);
}
