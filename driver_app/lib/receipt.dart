import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'api.dart';
import 'state.dart';

/// A collection receipt (80mm roll), printed through the system dialog —
/// a paired Bluetooth thermal printer shows up there like any other printer.
/// Uses the bundled Amiri font (OFL) so Arabic prints correctly.
pw.Font? _amiri, _amiriBold;

Future<pw.ThemeData> _receiptTheme() async {
  _amiri ??= pw.Font.ttf(await rootBundle.load('assets/fonts/Amiri-Regular.ttf'));
  _amiriBold ??= pw.Font.ttf(await rootBundle.load('assets/fonts/Amiri-Bold.ttf'));
  return pw.ThemeData.withFont(base: _amiri!, bold: _amiriBold!);
}

Future<Uint8List> buildReceipt(Stop s, String driverName, {String company = '', Uint8List? logo}) async {
  final theme = await _receiptTheme();
  final ar = S.lang == 'ar';
  final doc = pw.Document(theme: theme);
  final now = DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat(80 * PdfPageFormat.mm, 200 * PdfPageFormat.mm, marginAll: 6 * PdfPageFormat.mm),
    build: (_) => pw.Directionality(
      textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        if (logo != null) ...[
          pw.Center(child: pw.Image(pw.MemoryImage(logo), height: 42, fit: pw.BoxFit.contain)),
          pw.SizedBox(height: 4),
        ],
        pw.Center(child: pw.Text(company.isNotEmpty ? company : (ar ? 'مسار' : 'MASAR'),
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold))),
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
        pw.Center(child: pw.Text(S.t('thanks'), style: const pw.TextStyle(fontSize: 10))),
      ]),
    ),
  ));
  return doc.save();
}

Future<void> printReceipt(Stop s, String driverName) async {
  Uint8List? logo;
  if (!kDemo && S.receiptLogo.isNotEmpty) logo = await S.api.fetchFile(S.receiptLogo);
  final bytes = await buildReceipt(s, driverName, company: S.receiptCompany, logo: logo);
  await Printing.layoutPdf(onLayout: (_) async => bytes);
}
