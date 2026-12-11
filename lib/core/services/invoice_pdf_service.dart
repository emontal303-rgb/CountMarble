import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart' as xl;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../utils/number_formatter.dart';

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
  final double quantity;
  final String description;
  final String categoryLabel;
  final double lengthCm;
  final double widthCm;
  final double squareMeters;
  final String thickness;
  final String notes;
  final double unitPrice;
  final double lineTotal;

  const PrintableLine({
    this.quantity = 1,
    required this.description,
    required this.categoryLabel,
    this.lengthCm = 0,
    this.widthCm = 0,
    required this.squareMeters,
    this.thickness = '',
    this.notes = '',
    this.unitPrice = 0,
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

  static String _fmtNum(double v) {
    if (v == 0) return '';
    return AppNum.fmt(v);
  }

  static Future<Uint8List> buildInvoicePdf(PrintableInvoiceData data) async {
    final doc = pw.Document();
    final cairoRegular = await PdfGoogleFonts.cairoRegular();
    final cairoBold = await PdfGoogleFonts.cairoBold();
    final accent = _templateAccents[data.templateId] ?? _templateAccents[1]!;
    const gold = PdfColor.fromInt(0xFFC8A24A);

    final rowsToShow = [...data.lines];
    while (rowsToShow.length < 10) {
      rowsToShow.add(const PrintableLine(
        quantity: 0,
        description: '',
        categoryLabel: '',
        squareMeters: 0,
        lineTotal: 0,
      ));
    }

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: cairoRegular, bold: cairoBold),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // Header Banner (Matches statement style)
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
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
                      pw.Text('بيان / فاتورة رخام وجرانيت', style: pw.TextStyle(color: PdfColors.white, fontSize: 13, fontWeight: pw.FontWeight.bold)),
                      pw.Text('رقم: ${data.invoiceNo}', style: const pw.TextStyle(color: gold, fontSize: 11)),
                      pw.Text('تحريراً في: ${data.issuedAt.toIso8601String().substring(0, 10)}', style: const pw.TextStyle(color: PdfColors.white, fontSize: 10)),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('اسم العميل: ${data.customerName}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                  pw.Text('ت: ${data.customerPhone.isEmpty ? "—" : data.customerPhone}', style: const pw.TextStyle(fontSize: 11)),
                ],
              ),
            ),
            pw.SizedBox(height: 10),

            // Grouped Header Row ("المقاس" spanning الطول | العرض | المساحة | السمك)
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey700, width: 0.8),
              columnWidths: const {
                0: pw.FlexColumnWidth(0.8), // العدد
                1: pw.FlexColumnWidth(2.0), // الصنف واللون
                2: pw.FlexColumnWidth(4.1), // المقاس (1.0 + 1.0 + 1.1 + 1.0)
                3: pw.FlexColumnWidth(1.9), // ملاحظات
                4: pw.FlexColumnWidth(1.6), // الحساب الإجمالي
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: accent),
                  children: [
                    _hdrCell('العدد'),
                    _hdrCell('الصنف واللون'),
                    _hdrCell('المقاس'),
                    _hdrCell('ملاحظات'),
                    _hdrCell('الحساب الإجمالي'),
                  ],
                ),
              ],
            ),

            // Sub-header + Data Rows
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey700, width: 0.8),
              columnWidths: const {
                0: pw.FlexColumnWidth(0.8), // العدد
                1: pw.FlexColumnWidth(2.0), // الصنف واللون
                2: pw.FlexColumnWidth(1.0), // الطول
                3: pw.FlexColumnWidth(1.0), // العرض
                4: pw.FlexColumnWidth(1.1), // المساحة
                5: pw.FlexColumnWidth(1.0), // السمك
                6: pw.FlexColumnWidth(1.9), // ملاحظات
                7: pw.FlexColumnWidth(1.6), // الحساب الإجمالي
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _subHdrCell(''),
                    _subHdrCell(''),
                    _subHdrCell('الطول'),
                    _subHdrCell('العرض'),
                    _subHdrCell('المساحة'),
                    _subHdrCell('السمك'),
                    _subHdrCell(''),
                    _subHdrCell('جنيه'),
                  ],
                ),
                ...rowsToShow.map((l) => pw.TableRow(
                      children: [
                        _dataCell(_fmtNum(l.quantity)),
                        _dataCell(l.description),
                        _dataCell(_fmtNum(l.lengthCm)),
                        _dataCell(_fmtNum(l.widthCm)),
                        _dataCell(_fmtNum(l.squareMeters)),
                        _dataCell(l.thickness),
                        _dataCell(l.notes),
                        _dataCell(_fmtNum(l.lineTotal), bold: l.lineTotal > 0),
                      ],
                    )),
              ],
            ),

            pw.SizedBox(height: 12),
            // Totals & Customer Current Account Summary
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: gold),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                children: [
                  pw.Text('السعر الإجمالي: ${AppNum.fmt(data.totalAmount)} ج.م', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                  pw.Text('المدفوع: ${AppNum.fmt(data.paidAmount)} ج.م', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                  pw.Text('الباقي: ${AppNum.fmt(data.remainingBalance)} ج.م', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                ],
              ),
            ),
            pw.Spacer(),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('استلمت البضاعة الموضحة أعلاه كاملة وبالمواصفات المطلوبة', style: const pw.TextStyle(fontSize: 9)),
                pw.Text('توقيع المستلم: .........................', style: const pw.TextStyle(fontSize: 9)),
              ],
            ),
            pw.Divider(color: PdfColors.grey400),
            pw.Center(child: pw.Text(data.footerText, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700))),
          ],
        ),
      ),
    );
    return doc.save();
  }

  static pw.Widget _hdrCell(String text) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 3),
        child: pw.Center(
          child: pw.Text(text, style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9.5)),
        ),
      );

  static pw.Widget _subHdrCell(String text) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: pw.Center(
          child: pw.Text(text, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5)),
        ),
      );

  static pw.Widget _dataCell(String text, {bool bold = false}) => pw.Container(
        height: 22,
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        child: pw.Text(
          text,
          style: pw.TextStyle(fontSize: 9, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal),
        ),
      );

  static Future<void> printInvoice(PrintableInvoiceData data) async {
    final bytes = await buildInvoicePdf(data);
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  static Future<void> exportToExcelAndShare(PrintableInvoiceData data) async {
    final workbook = xl.Excel.createExcel();
    final sheet = workbook['Invoice'];
    sheet.appendRow([
      xl.TextCellValue('العدد'),
      xl.TextCellValue('الصنف واللون'),
      xl.TextCellValue('الطول'),
      xl.TextCellValue('العرض'),
      xl.TextCellValue('المساحة'),
      xl.TextCellValue('السمك'),
      xl.TextCellValue('ملاحظات'),
      xl.TextCellValue('الحساب الإجمالي'),
    ]);
    for (final l in data.lines) {
      sheet.appendRow([
        xl.DoubleCellValue(l.quantity),
        xl.TextCellValue(l.description),
        xl.DoubleCellValue(l.lengthCm),
        xl.DoubleCellValue(l.widthCm),
        xl.DoubleCellValue(l.squareMeters),
        xl.TextCellValue(l.thickness),
        xl.TextCellValue(l.notes),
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
      'الإجمالي: ${AppNum.fmt(data.totalAmount)} ج.م\n'
      'المدفوع: ${AppNum.fmt(data.paidAmount)} ج.م\n'
      'الباقي: ${AppNum.fmt(data.remainingBalance)} ج.م',
    );
    final phone = data.customerPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.parse('https://wa.me/$phone?text=$msg');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
