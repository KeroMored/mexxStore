import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/app_database.dart';

class ThermalPrinter {
  // Paper settings for 80mm thermal printer
  static const double paperWidthMM = 80.0;
  static const double effectiveWidthMM = 72.0;
  static const double marginMM = 1.0;
  static const double ptPerMM = 2.83465;
  
  static double mmToPt(double mm) => mm * ptPerMM;
  
  static PdfPageFormat get thermalFormat => PdfPageFormat(
    mmToPt(effectiveWidthMM),
    double.infinity,
    marginTop: 0, // No top margin
    marginLeft: mmToPt(marginMM),
    marginRight: mmToPt(marginMM),
    marginBottom: mmToPt(marginMM),
  );

  static Future<void> printThermalInvoice(
    BuildContext context,
    Sale sale,
    List<SaleItem> items,
    AppDatabase database, // ✅ Add database parameter
  ) async {
    try {
      final pdf = await buildThermalDocument(sale, items, database, context: context);
      if (!context.mounted) return;
      await _directPrintPdf(context, pdf);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ في الطباعة: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  /// ✅ يبني ملف الفاتورة الحرارية (بنفس الشكل اللي بيتطبع) من غير ما يطبع
  static Future<pw.Document> buildThermalDocument(
    Sale sale,
    List<SaleItem> items,
    AppDatabase database, {
    BuildContext? context,
  }) async {
      // Load fonts with better error handling
      pw.Font ttf;
      pw.Font ttfBold;
      
      try {
        final fontData = await rootBundle.load('assets/fonts/NotoSansArabic-Regular.ttf');
        ttf = pw.Font.ttf(fontData);
        
        final fontBoldData = await rootBundle.load('assets/fonts/NotoSansArabic_Condensed-Bold.ttf');
        ttfBold = pw.Font.ttf(fontBoldData);
      } catch (fontError) {
        // If fonts fail to load, use system fallback fonts
        if (context != null && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تحذير: فشل تحميل الخطوط العربية، سيتم استخدام الخط الافتراضي'),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 2),
            ),
          );
        }
        
        // Use default fonts from printing package
        ttf = await PdfGoogleFonts.cairoRegular();
        ttfBold = await PdfGoogleFonts.cairoBold();
      }

      // Load logo
      final logoData = await rootBundle.load('assets/images/logoprint.jpg');
      final logoImage = pw.MemoryImage(logoData.buffer.asUint8List());

      // Load store info from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final storeName = prefs.getString('store_name') ?? 'اسم المتجر';
      final storeAddress = prefs.getString('store_address') ?? '';
      final storePhone = prefs.getString('store_phone') ?? '';
      final additionalPhones = prefs.getStringList('store_phones_additional') ?? [];
      final taxRate = prefs.getDouble('tax_rate') ?? 0.0;
      // ✅ إظهار رقم الفاتورة في الفاتورة المطبوعة (مقفول افتراضيًا)
      final showInvoiceNumber =
          prefs.getBool('show_invoice_number_on_receipt') ?? false;

      // Calculate tax amount
      final taxAmount = sale.subtotal * (taxRate / 100);

      // ✅ رقم الفاتورة بيتجاب بس لو الإعداد مفتوح
      final dailyInvoiceNumber =
          showInvoiceNumber ? await database.getDailyInvoiceNumber(sale.id) : null;
      
      // ✅ Calculate dynamic page height based on content
      final estimatedHeight = _calculatePageHeight(
        items.length,
        sale.discount > 0,
        taxAmount > 0,
        additionalPhones.length,
        storeAddress.isNotEmpty,
      );

      final pdf = pw.Document();

      pdf.addPage(
        pw.Page(
          pageFormat: _getDynamicThermalFormat(estimatedHeight),
          textDirection: pw.TextDirection.rtl,
          theme: pw.ThemeData.withFont(base: ttf, bold: ttfBold),
          build: (pw.Context context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // Header Section
              _buildHeader(logoImage, storeName, storeAddress, storePhone, additionalPhones, ttf, ttfBold),
              
              pw.Divider(thickness: 0.5),
              
              // ✅ باركود الفاتورة (في النص، فوق رقم الفاتورة والتاريخ)
              _buildInvoiceBarcode(sale),

              // Order Info Section
              _buildOrderInfo(sale, dailyInvoiceNumber, ttf, ttfBold),
              
              pw.SizedBox(height: 1),
              pw.Divider(thickness: 0.5),
              pw.SizedBox(height: 1),
              
              // Items Section
              _buildItems(items, ttfBold),
              
              pw.SizedBox(height: 1),
              
              // Divider before totals (only if discount or tax exists)
              if (sale.discount > 0 || taxAmount > 0)
                pw.Divider(thickness: 0.5),
              
              // Totals Section
              _buildTotals(sale, taxAmount, ttf, ttfBold),
              
              // Footer
              _buildFooter(ttfBold),
            ],
          ),
        ),
      );

      return pdf;
  }

  // ✅ Calculate dynamic page height based on content
  static double _calculatePageHeight(
    int itemCount,
    bool hasDiscount,
    bool hasTax,
    int additionalPhoneCount,
    bool hasAddress,
  ) {
    double heightMM = 0;
    
    // Header section
    heightMM += 100; // Logo
    heightMM += 10;  // Store name
    heightMM += 8 * (1 + additionalPhoneCount); // Phones
    heightMM += hasAddress ? 10 : 0; // Address
    heightMM += 5;   // Padding
    
    // Order info
    heightMM += 15;  // Order number + date
    
    // Items (approximately 8mm per item)
    heightMM += itemCount * 8;
    
    // Totals section
    heightMM += hasDiscount ? 8 : 0;
    heightMM += hasTax ? 8 : 0;
    heightMM += 12;  // Final total
    
    // Footer
    heightMM += 15;  // Thank you message + padding
    
    // Add extra buffer for safety (20mm)
    heightMM += 20;
    
    return heightMM;
  }

  // ✅ Get dynamic thermal format with calculated height
  static PdfPageFormat _getDynamicThermalFormat(double heightMM) {
    return PdfPageFormat(
      mmToPt(effectiveWidthMM),
      mmToPt(heightMM), // ✅ Use calculated height instead of infinity
      marginTop: 0,
      marginLeft: mmToPt(marginMM),
      marginRight: mmToPt(marginMM),
      marginBottom: mmToPt(marginMM),
    );
  }

  static pw.Widget _buildHeader(
    pw.MemoryImage logo,
    String storeName,
    String storeAddress,
    String storePhone,
    List<String> additionalPhones,
    pw.Font ttf,
    pw.Font ttfBold,
  ) {
    return pw.Column(
      children: [
        // Logo - Larger size (100x100 instead of 70x70) and no space above
        pw.Container(
          width: 100,
          height: 100,
          child: pw.Image(logo, fit: pw.BoxFit.contain),
        ),
        
        // Small space after logo
        pw.SizedBox(height: 2),
        
        // Phone numbers
        if (storePhone.isNotEmpty)
          pw.Center(
            child: pw.Text(
              storePhone,
              style: pw.TextStyle(font: ttf, fontSize: 10),
            ),
          ),
        
        // Additional phones
        ...additionalPhones.map((phone) => pw.Center(
          child: pw.Text(
            phone,
            style: pw.TextStyle(font: ttf, fontSize: 10),
          ),
        )),
        
        // Address
        if (storeAddress.isNotEmpty)
          pw.Center(
            child: pw.Text(
              storeAddress,
              style: pw.TextStyle(font: ttf, fontSize: 10),
              textAlign: pw.TextAlign.center,
              maxLines: 2,
            ),
          ),
      ],
    );
  }

  /// ✅ باركود الفاتورة (Code128) — يُطبع على الفاتورة عشان تتسكان في المرتجعات
  static pw.Widget _buildInvoiceBarcode(Sale sale) {
    if (sale.barcode.trim().isEmpty) return pw.SizedBox();
    return pw.Center(
      child: pw.Container(
        width: mmToPt(58),
        height: mmToPt(13),
        child: pw.BarcodeWidget(
          data: sale.barcode,
          barcode: pw.Barcode.code128(),
          drawText: true,
          textStyle: const pw.TextStyle(fontSize: 7),
        ),
      ),
    );
  }

  // ✅ رقم الفاتورة بيظهر في الفاتورة المطبوعة بس لو إعداد «إظهار رقم الفاتورة» مفتوح.
  // الرقم نفسه موجود دايمًا جوه التطبيق (الفواتير، التفاصيل، المرتجعات).
  static pw.Widget _buildOrderInfo(Sale sale, int? dailyInvoiceNumber, pw.Font ttf, pw.Font ttfBold) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Order number - fontSize: 9, font: bold (✅ use daily number)
        if (dailyInvoiceNumber != null)
          pw.Text(
            'رقم: $dailyInvoiceNumber',
            style: pw.TextStyle(font: ttfBold, fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),

        // Date - fontSize: 9, font: regular
        pw.Text(
          'التاريخ: ${DateFormat('yyyy-MM-dd HH:mm').format(sale.createdAt)}',
          style: pw.TextStyle(font: ttf, fontSize: 9),
        ),
      ],
    );
  }

  static pw.Widget _buildItems(List<SaleItem> items, pw.Font ttfBold) {
    return pw.Column(
      children: items.map((item) {
        return pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 0.5),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              // Product name with quantity - Note the spaces: " (qty) "
              pw.Expanded(
                child: pw.Text(
                  '${item.itemName}  (${item.qty})  ',
                  style: pw.TextStyle(
                    font: ttfBold,
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(width: 2),
              // Line total
              pw.Text(
                item.lineTotal.toStringAsFixed(2),
                style: pw.TextStyle(
                  font: ttfBold,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  static pw.Widget _buildTotals(
    Sale sale,
    double taxAmount,
    pw.Font ttf,
    pw.Font ttfBold,
  ) {
    return pw.Column(
      children: [
        pw.SizedBox(height: 1),
        
        // Discount row (if > 0) - fontSize: 10, font: bold
        if (sale.discount > 0)
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'الخصم:',
                style: pw.TextStyle(
                  font: ttfBold,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                '-${sale.discount.toStringAsFixed(2)}',
                style: pw.TextStyle(
                  font: ttfBold,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        
        // Tax row (if > 0) - fontSize: 10, font: bold
        if (taxAmount > 0)
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'الضريبة:',
                style: pw.TextStyle(
                  font: ttfBold,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                taxAmount.toStringAsFixed(2),
                style: pw.TextStyle(
                  font: ttfBold,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        
        // Thicker divider before total (1pt instead of 0.5pt)
        pw.Divider(thickness: 1),
        
        // Final total - fontSize: 12, font: bold (LARGER than other amounts)
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'الإجمالي:',
              style: pw.TextStyle(
                font: ttfBold,
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              '${(sale.total + taxAmount).toStringAsFixed(2)} ج.م',
              style: pw.TextStyle(
                font: ttfBold,
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildFooter(pw.Font ttfBold) {
    return pw.Column(
      children: [
        pw.SizedBox(height: 3),
        pw.Center(
          child: pw.Text(
            'شكراً لزيارتكم',
            style: pw.TextStyle(
              font: ttfBold,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  static Future<void> _directPrintPdf(BuildContext context, pw.Document pdf) async {
    try {
      // Get all available printers
      final printers = await Printing.listPrinters();
      
      // Filter out virtual printers
      final realPrinters = printers.where((printer) {
        final name = printer.name.toLowerCase();
        return !name.contains('pdf') &&
               !name.contains('onenote') &&
               !name.contains('xps') &&
               !name.contains('fax') &&
               !name.contains('microsoft');
      }).toList();

      if (realPrinters.isEmpty) {
        throw Exception('لا توجد طابعات متاحة');
      }

      // Use first real printer
      final printer = realPrinters.first;
      
      await Printing.directPrintPdf(
        printer: printer,
        onLayout: (format) async => pdf.save(),
        format: thermalFormat,
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تمت الطباعة على: ${printer.name}'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل الطباعة: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      rethrow;
    }
  }
}
