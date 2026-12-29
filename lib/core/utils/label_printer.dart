import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ✅ بيانات ملصق باركود واحد
class LabelData {
  final String code;
  final String name;

  /// اللون / المقاس إن وجد
  final String? variant;

  /// سعر البيع إن أردنا طباعته على الملصق
  final double? price;

  const LabelData({
    required this.code,
    required this.name,
    this.variant,
    this.price,
  });
}

/// ✅ طباعة ملصقات الباركود (Code128) على ورقة A4
/// تُستخدم من الطلبيات ومن نافذة الصنف في المخزن
class LabelPrinter {
  /// أقصى عدد ملصقات في الطبعة الواحدة (حماية من الأرقام الكبيرة بالخطأ)
  static const int maxLabelsPerJob = 200;

  static Future<void> printLabels(
    BuildContext context,
    List<LabelData> labels, {
    String? storeName,
  }) async {
    if (labels.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('لا توجد ملصقات للطباعة'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (labels.length > maxLabelsPerJob) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'عدد الملصقات ${labels.length} أكبر من الحد المسموح ($maxLabelsPerJob). قلّل الكمية.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    // اسم المتجر من الإعدادات (بدل الاسم الثابت القديم)
    var name = storeName;
    if (name == null || name.trim().isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        name = prefs.getString('store_name');
      } catch (_) {
        name = null;
      }
    }
    final storeLabel = (name ?? '').trim();

    pw.Font baseFont;
    pw.Font boldFont;

    try {
      final regular = await rootBundle.load('assets/fonts/cairo.ttf');
      baseFont = pw.Font.ttf(regular);
      final bold = await rootBundle.load('assets/fonts/NotoSansArabic_Condensed-Bold.ttf');
      boldFont = pw.Font.ttf(bold);
    } catch (_) {
      baseFont = await PdfGoogleFonts.cairoRegular();
      boldFont = await PdfGoogleFonts.cairoBold();
    }

    const int itemsPerRow = 4;
    const int rowsPerPage = 10;
    const int itemsPerPage = itemsPerRow * rowsPerPage;

    final pdf = pw.Document();

    for (int pageStart = 0; pageStart < labels.length; pageStart += itemsPerPage) {
      final pageEnd = (pageStart + itemsPerPage > labels.length)
          ? labels.length
          : pageStart + itemsPerPage;
      final pageLabels = labels.sublist(pageStart, pageEnd);

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          theme: pw.ThemeData.withFont(base: baseFont, bold: boldFont),
          margin: const pw.EdgeInsets.all(20),
          build: (context) => pw.Wrap(
            spacing: 8,
            runSpacing: 8,
            children: pageLabels
                .map((label) => _buildLabel(label, storeLabel, baseFont, boldFont))
                .toList(),
          ),
        ),
      );
    }

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: 'barcodes_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  /// ✅ نفس الملصق مكرراً بعدد القطع
  static List<LabelData> repeat(LabelData label, int qty) {
    final count = qty < 0 ? 0 : qty;
    return List<LabelData>.generate(count, (_) => label, growable: false);
  }

  static pw.Widget _buildLabel(
    LabelData data,
    String storeLabel,
    pw.Font baseFont,
    pw.Font boldFont,
  ) {
    final title = data.variant == null || data.variant!.trim().isEmpty
        ? data.name
        : '${data.name} - ${data.variant}';
    final shortTitle = title.length > 26 ? '${title.substring(0, 26)}...' : title;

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
          pw.Text(
            shortTitle,
            style: pw.TextStyle(
              fontSize: 7,
              fontWeight: pw.FontWeight.bold,
              font: boldFont,
            ),
            textAlign: pw.TextAlign.center,
            textDirection: pw.TextDirection.rtl,
            maxLines: 1,
          ),
          pw.Container(
            height: 28,
            child: pw.BarcodeWidget(
              data: data.code,
              barcode: pw.Barcode.code128(),
              drawText: false,
            ),
          ),
          if (storeLabel.isNotEmpty)
            pw.Text(
              storeLabel,
              style: pw.TextStyle(fontSize: 6, font: baseFont),
              textAlign: pw.TextAlign.center,
              textDirection: pw.TextDirection.rtl,
              maxLines: 1,
            ),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(data.code, style: pw.TextStyle(fontSize: 6, font: baseFont)),
              if (data.price != null && data.price! > 0)
                pw.Text(
                  '${data.price!.toStringAsFixed(0)} ج.م',
                  style: pw.TextStyle(
                    fontSize: 7,
                    fontWeight: pw.FontWeight.bold,
                    font: boldFont,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
