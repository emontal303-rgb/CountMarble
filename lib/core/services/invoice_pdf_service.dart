import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart' as xl;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class PrintableInvoiceData {
  final String invoiceNo;
  final String companyName;
  final String headerText;
  final String footerText;
  final String customerName;
  final String customerPhone;
  final DateTime issuedAt;
  final int templateId; // 1..5
  final double previousBalance;
  final double totalAmount;
  final double paidAmount;
  final List<PrintableLine> lines;
  // NOTE: Supplier name and cost price are STRICTLY excluded from PrintableInvoiceData!

  const PrintableInvoiceData({
    required this.invoiceNo,
    required this.companyName,
    required this.headerText,
    required this.footerText,
    required this.customerName,
    required this.customerPhone,
    required this.issuedAt,
    required this.templateId,
    required this.previousBalance,
    required this.totalAmount,
    required this.paidAmount,
    required this.lines,
  });

  double get remainingBalance => previousBalance + (totalAmount - paidAmount);
}

class PrintableLine {
  final String description;
  final String categoryLabel;
  final double squareMeters;
  final double unitPrice;
  final double lineTotal;

  const PrintableLine({
    required this.description,
    required this.categoryLabel,
    required this.squareMeters,
    required this.unitPrice,
    required this.lineTotal,
  });
}

class InvoicePdfService {
  static const Map<int, PdfColor> _templateAccents = {
    1: PdfColor.fromInt(0xFF0F1E3A), // 1. الملكي الكحلي والذهبي
    2: PdfColor.fromInt(0xFF1F2937), // 2. الكلاسيكي الرمادي الداكن
    3: PdfColor.fromInt(0xFF14532D), // 3. الزمردي الفاخر
    4: PdfColor.fromInt(0xFF7C2D12), // 4. البرونزي الرخامي
    5: PdfColor.fromInt(0xFF312E81), // 5. الحديث المينيمال
  };

  static Future<Uint8List> buildInvoicePdf(PrintableInvoiceData data) async {
    final doc = pw.Document();
    final cairoRegular = await PdfGoogleFonts.cairoRegular();
    final cairoBold = await PdfGoogleFonts.cairoBold();
    final accent = _templateAccents[data.templateId] ?? _templateAccents[1]!;
    const gold = PdfColor.fromInt(0xFFC8A24A);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: cairoRegular, bold: cairoBold),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // Header Banner
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: accent,
                borderRadius: pw.BorderRadius.circular(10),
                border: pw.Border(bottom: pw.BorderSide(color: gold, width: 3)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(data.companyName, style: pw.TextStyle(color: gold, fontSize: 20, fontWeight: pw.FontWeight.bold)),
                      if (data.headerText.isNotEmpty)
                        pw.Text(data.headerText, style: const pw.TextStyle(color: PdfColors.white, fontSize: 10)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('فاتورة مبيعات رخام', style: pw.TextStyle(color: PdfColors.white, fontSize: 14, fontWeight: pw.FontWeight.bold)),
                      pw.Text('رقم: ${data.invoiceNo}', style: const pw.TextStyle(color: gold, fontSize: 11)),
                      pw.Text('التاريخ: ${data.issuedAt.toIso8601String().substring(0, 10)}', style: const pw.TextStyle(color: PdfColors.white, fontSize: 10)),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),
            pw.Text('العميل: ${data.customerName}   |   الهاتف: ${data.customerPhone}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
            pw.SizedBox(height: 10),
            // Items Table (NO Supplier Name, NO Cost Price)
            pw.TableHelper.fromTextArray(
              headerDecoration: pw.BoxDecoration(color: accent),
              headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 10),
              cellStyle: const pw.TextStyle(fontSize: 10),
              headers: ['الإجمالي (ج.م)', 'سعر المتر', 'الكمية (م²)', 'القسم', 'البيان'],
              data: data.lines
                  .map((l) => [
                        l.lineTotal.toStringAsFixed(2),
                        l.unitPrice.toStringAsFixed(2),
                        l.squareMeters.toStringAsFixed(2),
                        l.categoryLabel,
                        l.description,
                      ])
                  .toList(),
            ),
            pw.SizedBox(height: 16),
            // Totals & Customer Current Account Summary
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: gold),
              ),
              child: pw.Column(
                children: [
                  _row('إجمالي الفاتورة', '${data.totalAmount.toStringAsFixed(2)} ج.م'),
                  _row('المدفوع', '${data.paidAmount.toStringAsFixed(2)} ج.م'),
                  _row('الرصيد السابق', '${data.previousBalance.toStringAsFixed(2)} ج.م'),
                  pw.Divider(color: gold),
                  _row('صافي الرصيد الحالي للعميل', '${data.remainingBalance.toStringAsFixed(2)} ج.م', bold: true),
                ],
              ),
            ),
            pw.Spacer(),
            pw.Divider(color: PdfColors.grey400),
            pw.Center(child: pw.Text(data.footerText, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700))),
          ],
        ),
      ),
    );
    return doc.save();
  }

  static pw.Widget _row(String label, String val, {bool bold = false}) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, fontSize: 11)),
          pw.Text(val, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, fontSize: 11)),
        ],
      );

  static Future<void> printInvoice(PrintableInvoiceData data) async {
    final bytes = await buildInvoicePdf(data);
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  static Future<void> exportToExcelAndShare(PrintableInvoiceData data) async {
    final workbook = xl.Excel.createExcel();
    final sheet = workbook['Invoice'];
    sheet.appendRow([xl.TextCellValue('البيان'), xl.TextCellValue('القسم'), xl.TextCellValue('المساحة م²'), xl.TextCellValue('سعر المتر'), xl.TextCellValue('الإجمالي')]);
    for (final l in data.lines) {
      sheet.appendRow([
        xl.TextCellValue(l.description),
        xl.TextCellValue(l.categoryLabel),
        xl.DoubleCellValue(l.squareMeters),
        xl.DoubleCellValue(l.unitPrice),
        xl.DoubleCellValue(l.lineTotal),
      ]);
    }
    final bytes = workbook.encode();
    if (bytes == null) return;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/Invoice_${data.invoiceNo}.xlsx');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(file.path)], text: 'فاتورة رقم ${data.invoiceNo}');
  }

  static Future<void> shareViaWhatsApp(PrintableInvoiceData data) async {
    final msg = Uri.encodeComponent(
      'مرحباً ${data.customerName}\n'
      'فاتورة رقم: ${data.invoiceNo} من ${data.companyName}\n'
      'الإجمالي: ${data.totalAmount.toStringAsFixed(2)} ج.م\n'
      'المدفوع: ${data.paidAmount.toStringAsFixed(2)} ج.م\n'
      'الرصيد الحالي: ${data.remainingBalance.toStringAsFixed(2)} ج.م',
    );
    final phone = data.customerPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.parse('https://wa.me/$phone?text=$msg');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
