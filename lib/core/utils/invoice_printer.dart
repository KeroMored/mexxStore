import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:barcode_widget/barcode_widget.dart' as bw;
import 'package:intl/intl.dart';
import '../../core/database/app_database.dart';

class InvoicePrinter {
  static bool _isFullReturn(List<SaleItem> saleItems, List<ReturnItem> returnItems) {
    if (returnItems.length != saleItems.length) return false;
    
    for (var returnItem in returnItems) {
      final saleItem = saleItems.where((si) => si.itemId == returnItem.itemId).firstOrNull;
      if (saleItem == null || returnItem.qty != saleItem.qty) return false;
    }
    
    return true;
  }
  
  static Future<void> printInvoice(
    BuildContext context,
    Sale sale,
    List<SaleItem> items, {
    bool directPrint = false,
  }) async {
    // Load Arabic fonts properly for RTL text rendering
    final arabicFontRegularData = await rootBundle
        .load('assets/fonts/cairo.ttf')
        .then((byteData) => byteData.buffer.asUint8List());
    final arabicFontRegular = pw.Font.ttf(arabicFontRegularData.buffer.asByteData());
    
    final arabicFontBoldData = await rootBundle
        .load('assets/fonts/NotoSansArabic_Condensed-Bold.ttf')
        .then((byteData) => byteData.buffer.asUint8List());
    final arabicFontBold = pw.Font.ttf(arabicFontBoldData.buffer.asByteData());
    
    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(
          base: arabicFontRegular,
          bold: arabicFontBold,
        ),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Header
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                         pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'فاتورة بيع',
                        style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                          font: arabicFontBold,
                        ),
                        textDirection: pw.TextDirection.rtl,
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'رقم الفاتورة: ${sale.id}',
                        style: pw.TextStyle(fontSize: 12, font: arabicFontRegular),
                        textDirection: pw.TextDirection.rtl,
                      ),
                    ],
                  ),
              
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Vikings Store',
                        style: pw.TextStyle(
                          fontSize: 24,
                          fontWeight: pw.FontWeight.bold,
                          font: arabicFontBold,
                        ),
                        textDirection: pw.TextDirection.rtl,
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'هاتف: 0123456789',
                        style: pw.TextStyle(fontSize: 12, font: arabicFontRegular),
                        textDirection: pw.TextDirection.rtl,
                      ),
                    ],
                  ),
             ],
              ),
              pw.SizedBox(height: 20),
              pw.Divider(),
              pw.SizedBox(height: 10),
              
              // Invoice details
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
               
                     // Barcode
                  pw.Container(
                    width: 150,
                    height: 50,
                    child: pw.BarcodeWidget(
                      data: sale.barcode,
                      barcode: pw.Barcode.code128(),
                      drawText: true,
                    ),
                  ),
           
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'التاريخ: ${DateFormat('yyyy-MM-dd HH:mm').format(sale.date)}',
                        style: pw.TextStyle(fontSize: 12, font: arabicFontRegular),
                        textDirection: pw.TextDirection.rtl,
                      ),
                      if (sale.customerName != null)
                        pw.Text(
                          'العميل: ${sale.customerName}',
                          style: pw.TextStyle(fontSize: 12, font: arabicFontRegular),
                          textDirection: pw.TextDirection.rtl,
                        ),
                    ],
                  ),
            
           
                ],
              ),
              pw.SizedBox(height: 20),
              
              // Items table
              pw.Table(
                border: pw.TableBorder.all(),
                children: [
                  // Header
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                    children: [
                   
                     
                      
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'الإجمالي',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: arabicFontBold),
                          textDirection: pw.TextDirection.rtl,
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'الكمية',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: arabicFontBold),
                          textDirection: pw.TextDirection.rtl,
                        ),
                      ),
                       pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'السعر',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: arabicFontBold),
                          textDirection: pw.TextDirection.rtl,
                        ),
                      ),
                         pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'الصنف',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: arabicFontBold),
                          textDirection: pw.TextDirection.rtl,
                        ),
                      ),
                    ],
                  ),
                  // Items
                  ...items.map((item) => pw.TableRow(
                    children: [
                  
                    
                     
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          '${item.lineTotal.toStringAsFixed(2)} ج.م',
                          style: pw.TextStyle(font: arabicFontRegular),
                          textDirection: pw.TextDirection.rtl,
                        ),
                      ),
 pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          '${item.qty}',
                          style: pw.TextStyle(font: arabicFontRegular),
                        ),
                      ),

  pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          '${item.price.toStringAsFixed(2)} ج.م',
                          style: pw.TextStyle(font: arabicFontRegular),
                          textDirection: pw.TextDirection.rtl,
                        ),
                      ),
                          pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          item.itemName,
                          style: pw.TextStyle(font: arabicFontRegular),
                          textDirection: pw.TextDirection.rtl,
                        ),
                      ),
                    ],
                  )),
                ],
              ),
              pw.SizedBox(height: 20),
              
              // Totals
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Container(
                  width: 200,
                  child: pw.Column(
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                        
                          pw.Text(
                            '${sale.subtotal.toStringAsFixed(2)} ج.م',
                            style: pw.TextStyle(font: arabicFontRegular),
                            textDirection: pw.TextDirection.rtl,
                          ),
                        pw.Text(
                            'المجموع الفرعي:',
                            style: pw.TextStyle(font: arabicFontRegular),
                            textDirection: pw.TextDirection.rtl,
                          ),  ],
                      ),
                      pw.SizedBox(height: 4),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [    pw.Text(
                            '-${sale.discount.toStringAsFixed(2)} ج.م',
                            style: pw.TextStyle(font: arabicFontRegular),
                            textDirection: pw.TextDirection.rtl,
                          ),
                          pw.Text(
                            'الخصم:',
                            style: pw.TextStyle(font: arabicFontRegular),
                            textDirection: pw.TextDirection.rtl,
                          ),
                      
                        ],
                      ),
                      pw.Divider(),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                        
                          pw.Text(
                            '${sale.total.toStringAsFixed(2)} ج.م',
                            style: pw.TextStyle(
                              fontSize: 16,
                              fontWeight: pw.FontWeight.bold,
                              font: arabicFontBold,
                            ),
                            textDirection: pw.TextDirection.rtl,
                          ),
                       pw.Text(
                            'الإجمالي:',
                            style: pw.TextStyle(
                              fontSize: 16,
                              fontWeight: pw.FontWeight.bold,
                              font: arabicFontBold,
                            ),
                            textDirection: pw.TextDirection.rtl,
                          ),
                        
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              pw.Spacer(),
              pw.Divider(),
              pw.Center(
                child: pw.Text(
                  'شكراً لتعاملكم معنا',
                  style: pw.TextStyle(fontSize: 14, font: arabicFontRegular),
                  textDirection: pw.TextDirection.rtl,
                ),
              ),
            ],
          );
        },
      ),
    );

    if (directPrint) {
      // Try to print directly to default printer
      try {
        final printer = await Printing.pickPrinter(context: context);
        if (printer != null) {
          await Printing.directPrintPdf(
            printer: printer,
            onLayout: (format) async => pdf.save(),
          );
        } else {
          // If no printer selected, show print dialog
          await Printing.layoutPdf(
            onLayout: (format) async => pdf.save(),
            name: 'invoice_${sale.barcode}.pdf',
          );
        }
      } catch (e) {
        // If direct print fails, show print dialog
        await Printing.layoutPdf(
          onLayout: (format) async => pdf.save(),
          name: 'invoice_${sale.barcode}.pdf',
        );
      }
    } else {
      // Show print dialog
      await Printing.layoutPdf(
        onLayout: (format) async => pdf.save(),
        name: 'invoice_${sale.barcode}.pdf',
      );
    }
  }

  static void showInvoicePreview(
    BuildContext context,
    Sale sale,
    List<SaleItem> items,
    [Return? returnData,
    List<ReturnItem>? returnItems,]
  ) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Container(
          width: 400,
          constraints: const BoxConstraints(maxHeight: 700),
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'معاينة الفاتورة',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Center(
                      child: Text(
                        'فاتورة رقم: ${sale.id}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: Column(
                        children: [
                          bw.BarcodeWidget(
                            data: sale.barcode,
                            barcode: bw.Barcode.code128(),
                            width: 250,
                            height: 60,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                sale.barcode,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(Icons.copy, size: 18),
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: sale.barcode));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('تم نسخ الباركود'),
                                      duration: Duration(seconds: 1),
                                    ),
                                  );
                                },
                                tooltip: 'نسخ الباركود',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text('التاريخ: ${DateFormat('yyyy-MM-dd HH:mm').format(sale.date)}'),
                    if (sale.customerName != null) Text('العميل: ${sale.customerName}'),
                    
                    // Return information
                    if (returnData != null && returnItems != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.assignment_return, color: Colors.red, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  _isFullReturn(items, returnItems) ? 'مرتجع بالكامل' : 'مرتجع جزئي',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red.shade900,
                                  ),
                                ),
                              ],
                            ),
                            if (!_isFullReturn(items, returnItems)) ...[
                              const SizedBox(height: 8),
                              const Text('الأصناف المرتجعة:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              ...returnItems.map((returnItem) => Padding(
                                padding: const EdgeInsets.only(right: 16, top: 4),
                                child: Text(
                                  '• ${returnItem.itemName} (الكمية: ${returnItem.qty})',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              )),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              'المبلغ المسترد: ${returnData.refundAmount.toStringAsFixed(2)} ج.م',
                              style: TextStyle(fontSize: 11, color: Colors.red.shade900),
                            ),
                          ],
                        ),
                      ),
                    ],
                    
                    const Divider(),
                    const Text('الأصناف:', style: TextStyle(fontWeight: FontWeight.bold)),
                    ...items.map((item) {
                      final isReturned = returnItems?.any((ri) => ri.itemId == item.itemId) ?? false;
                      final returnedQty = isReturned 
                          ? returnItems!.firstWhere((ri) => ri.itemId == item.itemId).qty 
                          : 0;
                      
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                item.itemName,
                                style: TextStyle(
                                  decoration: isReturned && returnedQty == item.qty 
                                      ? TextDecoration.lineThrough 
                                      : null,
                                  color: isReturned && returnedQty == item.qty 
                                      ? Colors.grey 
                                      : null,
                                ),
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${item.qty} × ${item.price.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    decoration: isReturned && returnedQty == item.qty 
                                        ? TextDecoration.lineThrough 
                                        : null,
                                    color: isReturned && returnedQty == item.qty 
                                        ? Colors.grey 
                                        : null,
                                  ),
                                ),
                                if (isReturned && returnedQty < item.qty)
                                  Text(
                                    'مرتجع: $returnedQty',
                                    style: const TextStyle(fontSize: 10, color: Colors.red),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('المجموع الفرعي:'),
                        Text('${sale.subtotal.toStringAsFixed(2)} ج.م'),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('الخصم:'),
                        Text('-${sale.discount.toStringAsFixed(2)} ج.م'),
                      ],
                    ),
                    if (returnData != null) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'المرتجع:',
                            style: TextStyle(color: Colors.red),
                          ),
                          Text(
                            '-${returnData.refundAmount.toStringAsFixed(2)} ج.م',
                            style: const TextStyle(color: Colors.red),
                          ),
                        ],
                      ),
                    ],
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          returnData != null ? 'الإجمالي النهائي:' : 'الإجمالي:',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          returnData != null 
                              ? '${(sale.total - returnData.refundAmount).toStringAsFixed(2)} ج.م'
                              : '${sale.total.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('إغلاق'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      printInvoice(context, sale, items, directPrint: false);
                    },
                    icon: const Icon(Icons.preview),
                    label: const Text('معاينة'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.pop(context);
                      await printInvoice(context, sale, items, directPrint: true);
                    },
                    icon: const Icon(Icons.print),
                    label: const Text('طباعة مباشرة'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
