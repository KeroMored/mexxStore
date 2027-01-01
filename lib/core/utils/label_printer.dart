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

    final pdf = await buildLabelsDocument(labels, storeName: storeName);

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: 'barcodes_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  /// ✅ يبني ملف الملصقات نفسه (بدون طباعة) — مستخدم في الطباعة وفي الاختبارات
  static Future<pw.Document> buildLabelsDocument(
    List<LabelData> labels, {
    String? storeName,
  }) async {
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

    // ✅ مفتاح «إظهار السعر على الباركود» من إعدادات الفاتورة (مفتوح افتراضيًا)
    var showPrice = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      showPrice = prefs.getBool('show_price_on_label') ?? true;
    } catch (_) {
      showPrice = true;
    }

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

    // ✅ خط القياس: بنستخدمه عشان نعرف أكبر حجم يدخل في عرض الملصق
    final measureFont = boldFont.getFont(pw.Context(document: pdf.document));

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
                .map((label) => _buildLabel(
                    label, storeLabel, baseFont, boldFont, measureFont, showPrice))
                .toList(),
          ),
        ),
      );
    }

    return pdf;
  }

  /// ✅ نفس الملصق مكرراً بعدد القطع
  static List<LabelData> repeat(LabelData label, int qty) {
    final count = qty < 0 ? 0 : qty;
    return List<LabelData>.generate(count, (_) => label, growable: false);
  }

  /// ✅ عرض نص عند حجم خط معيّن (بالنقاط) — بيستخدمه سطر المنتج
  /// عشان يختار أكبر حجم يدخل في عرض الملصق.
  static double _textWidth(PdfFont font, String text, double fontSize) {
    try {
      return font.stringMetrics(text).width * fontSize;
    } catch (_) {
      // لو القياس فشل لأي سبب: تقدير تقريبي آمن
      return text.length * fontSize * 0.5;
    }
  }

  static pw.Widget _buildLabel(
    LabelData data,
    String storeLabel,
    pw.Font baseFont,
    pw.Font boldFont,
    PdfFont measureFont,
    bool showPrice,
  ) {
    // ✅ الترتيب من فوق لتحت: سطر المنتج (الاسم + اللون + / + المقاس) →
    //    الباركود → سطر واحد فيه: الكود على الشمال، اسم المحل في النص،
    //    والسعر على اليمين (لما السعر يكون ظاهر بس).
    final name = data.name.trim().isEmpty ? data.code : data.name.trim();
    final variant = (data.variant ?? '').trim();

    // ✅ سطر واحد: الاسم ثم اللون ثم «/» ثم المقاس
    final productLine = variant.isEmpty ? name : '$name $variant';

    // ✅ حجم الخط: نكبر لحد ما السطر يدخل، وبحد أدنى مقروء؛ ولو حتى
    //    بالحد الأدنى مش داخل، بيلتف لسطرين بدل ما يتقص.
    const double labelInnerWidth = 122;
    const double maxNameFont = 8.0;
    const double minNameFont = 6.0;
    double nameFontSize = minNameFont;
    var nameLines = 2;
    for (double size = maxNameFont; size >= minNameFont - 0.001; size -= 0.25) {
      if (_textWidth(measureFont, productLine, size) <= labelInnerWidth) {
        nameFontSize = size;
        nameLines = 1;
        break;
      }
    }

    // ✅ لو السطر احتاج سطرين، الباركود والسطر اللي تحته ينزلوا شوية
    //    عشان مفيش أي تراكب بين النص والباركود.
    final barcodeTop = nameLines == 2 ? 28.0 : 26.0;
    final bottomRowTop = nameLines == 2 ? 50.0 : 48.0;

    final price = (showPrice && data.price != null && data.price! > 0)
        ? '${data.price!.toStringAsFixed(0)} ج.م'
        : '';

    return pw.Container(
      width: 130,
      height: 70,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
        borderRadius: pw.BorderRadius.circular(2),
      ),
      // ✅ مواضع ثابتة بدل Column، عشان كل سطر ياخد مكانه بالظبط
      child: pw.Stack(
        children: [
          // ✅ سطر المنتج فوق الباركود: الاسم واللون والمقاس مع بعض، متوسّط
          pw.Positioned(
            top: nameLines == 2 ? 2 : 3,
            left: 4,
            right: 4,
            child: pw.Text(
              productLine,
              style: pw.TextStyle(
                fontSize: nameFontSize,
                fontWeight: pw.FontWeight.bold,
                font: boldFont,
                lineSpacing: 0.9,
              ),
              textAlign: pw.TextAlign.center,
              textDirection: pw.TextDirection.rtl,
              maxLines: nameLines,
            ),
          ),
          pw.Positioned(
            top: barcodeTop,
            left: 5,
            right: 5,
            child: pw.Container(
              height: 20,
              child: pw.BarcodeWidget(
                data: data.code,
                barcode: pw.Barcode.code128(),
                drawText: false,
              ),
            ),
          ),
          // ✅ سطر واحد تحت الباركود مباشرة:
          //    الكود على الشمال — اسم المحل في النص — السعر على اليمين.
          //    العرضين على الطرفين متساويين، فالنص بيبقى متوسّط بالظبط،
          //    والـFittedBox بيمنع أي خروج عن الحد لو الكود أو الاسم طويل.
          pw.Positioned(
            top: bottomRowTop,
            left: 3,
            right: 3,
            child: pw.SizedBox(
              height: 11,
              child: pw.Directionality(
              textDirection: pw.TextDirection.ltr,
              child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                // الشمال: كود الصنف
                pw.SizedBox(
                  width: 34,
                  child: pw.FittedBox(
                    fit: pw.BoxFit.scaleDown,
                    alignment: pw.Alignment.centerLeft,
                    child: pw.Text(
                      data.code,
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        font: baseFont,
                      ),
                      textDirection: pw.TextDirection.ltr,
                      maxLines: 1,
                    ),
                  ),
                ),
                // النص: اسم المحل
                pw.Expanded(
                  child: pw.FittedBox(
                    fit: pw.BoxFit.scaleDown,
                    alignment: pw.Alignment.center,
                    child: pw.Text(
                      storeLabel,
                      style: pw.TextStyle(
                        fontSize: 7,
                        fontWeight: pw.FontWeight.bold,
                        font: boldFont,
                      ),
                      textAlign: pw.TextAlign.center,
                      textDirection: pw.TextDirection.rtl,
                      maxLines: 1,
                    ),
                  ),
                ),
                // اليمين: السعر (مكانه فاضي لما السعر مقفول)
                pw.SizedBox(
                  width: 34,
                  child: price.isEmpty
                      ? pw.SizedBox()
                      : pw.FittedBox(
                          fit: pw.BoxFit.scaleDown,
                          alignment: pw.Alignment.centerRight,
                          child: pw.Text(
                            price,
                            style: pw.TextStyle(
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                              font: boldFont,
                            ),
                            textAlign: pw.TextAlign.right,
                            textDirection: pw.TextDirection.rtl,
                            maxLines: 1,
                          ),
                        ),
                ),
              ],
              ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
