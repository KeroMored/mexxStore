import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/app_database.dart';

/// ✅ إيصال حركة صادر/وارد (80 مم) — يُطبع لكل حركة
class TransferReceiptPrinter {
  static const double effectiveWidthMM = 72.0;

  static Future<void> printReceipt(
    BuildContext context, {
    required Transfer transfer,
    required Shop shop,
    required List<TransferItem> items,
  }) async {
    try {
      pw.Font base;
      pw.Font bold;

      try {
        final regular = await rootBundle.load('assets/fonts/NotoSansArabic-Regular.ttf');
        base = pw.Font.ttf(regular);
        final boldData = await rootBundle.load('assets/fonts/NotoSansArabic_Condensed-Bold.ttf');
        bold = pw.Font.ttf(boldData);
      } catch (_) {
        base = await PdfGoogleFonts.cairoRegular();
        bold = await PdfGoogleFonts.cairoBold();
      }

      String storeName = '';
      try {
        final prefs = await SharedPreferences.getInstance();
        storeName = prefs.getString('store_name') ?? '';
      } catch (_) {}

      final isOut = transfer.kind == 'out';
      final heightMM = 70 + items.length * 9 + 45;

      final pdf = pw.Document();
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat(
            effectiveWidthMM * 2.83465,
            heightMM * 2.83465,
            marginTop: 0,
            marginLeft: 1 * 2.83465,
            marginRight: 1 * 2.83465,
            marginBottom: 1 * 2.83465,
          ),
          textDirection: pw.TextDirection.rtl,
          theme: pw.ThemeData.withFont(base: base, bold: bold),
          build: (ctx) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              if (storeName.isNotEmpty)
                pw.Center(
                  child: pw.Text(
                    storeName,
                    style: pw.TextStyle(font: bold, fontSize: 12),
                  ),
                ),
              pw.Center(
                child: pw.Text(
                  isOut ? 'إيصال صادر' : 'إيصال وارد',
                  style: pw.TextStyle(font: bold, fontSize: 13),
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text('المحل: ${shop.name}', style: pw.TextStyle(font: bold, fontSize: 9)),
              pw.Text(
                'التاريخ: ${DateFormat('yyyy-MM-dd HH:mm', 'ar').format(transfer.date)}',
                style: pw.TextStyle(fontSize: 9),
              ),
              pw.Text('رقم الحركة: #${transfer.id}', style: pw.TextStyle(fontSize: 9)),
              if ((transfer.notes ?? '').trim().isNotEmpty)
                pw.Text('ملاحظات: ${transfer.notes}', style: pw.TextStyle(fontSize: 8)),
              pw.Divider(thickness: 0.5),
              ...items.map((item) => pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 1),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          item.itemName,
                          style: pw.TextStyle(font: bold, fontSize: 9),
                        ),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(
                              '${item.qty} × ${item.purchasePrice.toStringAsFixed(2)}',
                              style: pw.TextStyle(fontSize: 8),
                            ),
                            pw.Text(
                              '${item.linePurchaseTotal.toStringAsFixed(2)} ج.م',
                              style: pw.TextStyle(font: bold, fontSize: 8),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )),
              pw.Divider(thickness: 0.5),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('إجمالي القطع', style: pw.TextStyle(fontSize: 9)),
                  pw.Text('${transfer.totalQty}', style: pw.TextStyle(font: bold, fontSize: 9)),
                ],
              ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('القيمة بسعر الشراء', style: pw.TextStyle(fontSize: 9)),
                  pw.Text(
                    '${transfer.totalPurchaseValue.toStringAsFixed(2)} ج.م',
                    style: pw.TextStyle(font: bold, fontSize: 10),
                  ),
                ],
              ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('القيمة بسعر البيع', style: pw.TextStyle(fontSize: 9)),
                  pw.Text(
                    '${transfer.totalSellingValue.toStringAsFixed(2)} ج.م',
                    style: pw.TextStyle(font: bold, fontSize: 9),
                  ),
                ],
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                isOut ? 'المستلم: ............................' : 'المسلّم: ............................',
                style: pw.TextStyle(fontSize: 8),
              ),
              pw.SizedBox(height: 4),
              pw.Center(
                child: pw.Text(
                  isOut ? 'بضاعة أمانة لدى المحل' : 'بضاعة واردة إلى المحل',
                  style: pw.TextStyle(fontSize: 7),
                ),
              ),
            ],
          ),
        ),
      );

      if (!context.mounted) return;
      await Printing.layoutPdf(
        onLayout: (format) async => pdf.save(),
        name: 'transfer_${transfer.id}.pdf',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل طباعة الإيصال: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
}
