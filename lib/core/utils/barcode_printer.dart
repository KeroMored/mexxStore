import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../features/inventory/presentation/screens/add_stock_screen.dart';

class BarcodePrinter {
  static Future<void> printBarcodes(BuildContext context, List<BarcodeData> barcodes) async {
    // Load Arabic fonts properly for RTL text rendering
    final arabicFontData = await rootBundle
        .load('assets/fonts/cairo.ttf')
        .then((byteData) => byteData.buffer.asUint8List());
    final arabicFont = pw.Font.ttf(arabicFontData.buffer.asByteData());
    
    final arabicFontBoldData = await rootBundle
        .load('assets/fonts/NotoSansArabic_Condensed-Bold.ttf')
        .then((byteData) => byteData.buffer.asUint8List());
    final arabicFontBold = pw.Font.ttf(arabicFontBoldData.buffer.asByteData());
    
    final pdf = pw.Document();

    // Print 4 columns x 10 rows per page (40 barcodes per page)
    const int itemsPerRow = 4;
    const int rowsPerPage = 10;
    const int itemsPerPage = itemsPerRow * rowsPerPage;

    for (int pageStart = 0; pageStart < barcodes.length; pageStart += itemsPerPage) {
      final pageEnd = (pageStart + itemsPerPage > barcodes.length) ? barcodes.length : pageStart + itemsPerPage;
      final pageBarcodes = barcodes.sublist(pageStart, pageEnd);

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          theme: pw.ThemeData.withFont(
            base: arabicFont,
            bold: arabicFontBold,
          ),
          margin: const pw.EdgeInsets.all(20),
          build: (context) {
            return pw.Wrap(
              spacing: 10,
              runSpacing: 10,
              children: pageBarcodes.map((data) => _buildBarcodeLabel(data, arabicFont, arabicFontBold)).toList(),
            );
          },
        ),
      );
    }

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: 'barcodes_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  static pw.Widget _buildBarcodeLabel(BarcodeData data, pw.Font arabicFont, pw.Font arabicFontBold) {
    // Each label: ~5cm x 2.5cm (suitable for standard label printers)
    return pw.Container(
      width: 130,
      height: 70,
      padding: const pw.EdgeInsets.all(4),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
        borderRadius: pw.BorderRadius.circular(2),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          // Product name (truncated)
          pw.Text(
            data.name.length > 20 ? '${data.name.substring(0, 20)}...' : data.name,
            style: pw.TextStyle(
              fontSize: 7, 
              fontWeight: pw.FontWeight.bold,
              font: arabicFontBold,
            ),
            textAlign: pw.TextAlign.center,
            textDirection: pw.TextDirection.rtl,
            maxLines: 1,
          ),
          // Barcode
          pw.Container(
            height: 30,
            child: pw.BarcodeWidget(
              data: data.code,
              barcode: pw.Barcode.code128(),
              drawText: false,
            ),
          ),
          // Store name
          pw.Text(
            'Vikings Store',
            style: pw.TextStyle(
              fontSize: 6,
              font: arabicFont,
            ),
            textAlign: pw.TextAlign.center,
            textDirection: pw.TextDirection.rtl,
          ),
          // Code and price
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                data.code, 
                style: pw.TextStyle(fontSize: 6, font: arabicFont),
              ),
              // pw.Text(
              //   '${data.price.toStringAsFixed(2)} ج.م', 
              //   style: pw.TextStyle(
              //     fontSize: 7, 
              //     fontWeight: pw.FontWeight.bold,
              //     font: arabicFontBold,
              //   ),
              //   textDirection: pw.TextDirection.rtl,
              // ),
            ],
          ),
        ],
      ),
    );
  }

  static Future<void> printSingleBarcode(BuildContext context, BarcodeData data) async {
    await printBarcodes(context, [data]);
  }
}
