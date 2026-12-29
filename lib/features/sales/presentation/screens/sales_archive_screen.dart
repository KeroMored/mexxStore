import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/invoice_printer.dart';

class SalesArchiveScreen extends StatefulWidget {
  final AppDatabase database;

  const SalesArchiveScreen({Key? key, required this.database}) : super(key: key);

  @override
  State<SalesArchiveScreen> createState() => _SalesArchiveScreenState();
}

class _SalesArchiveScreenState extends State<SalesArchiveScreen> {
  // Arabic month names
  static const List<String> arabicMonths = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
  ];
  
  // Arabic day names
  static const List<String> arabicDays = [
    'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'
  ];
  
  String _getArabicMonthYear(DateTime date) {
    return '${arabicMonths[date.month - 1]} ${date.year}';
  }
  
  String _getArabicDayDate(DateTime date) {
    final dayName = arabicDays[date.weekday - 1];
    final monthName = arabicMonths[date.month - 1];
    return '$dayName، ${date.day} $monthName';
  }

  Map<String, Map<String, List<Sale>>> _organizeSales(List<Sale> sales) {
    final Map<String, Map<String, List<Sale>>> organized = {};
    for (var sale in sales) {
      final monthKey = _getArabicMonthYear(sale.date);
      final dayKey = DateFormat('yyyy-MM-dd').format(sale.date);
      
      if (!organized.containsKey(monthKey)) {
        organized[monthKey] = {};
      }
      if (!organized[monthKey]!.containsKey(dayKey)) {
        organized[monthKey]![dayKey] = [];
      }
      organized[monthKey]![dayKey]!.add(sale);
    }
    return organized;
  }

  Map<int, Return?> _mapReturns(List<Return> returns) {
    final Map<int, Return?> returnsMap = {};
    for (var ret in returns) {
      returnsMap[ret.originalSaleId] = ret;
    }
    return returnsMap;
  }

  Future<void> _viewInvoice(Sale sale) async {
    final items = await widget.database.getSaleItems(sale.id);
    final returnData = await widget.database.getReturnBySaleId(sale.id);
    List<ReturnItem> returnItems = [];
    if (returnData != null) {
      returnItems = await widget.database.getReturnItems(returnData.id);
    }
    if (mounted) {
      InvoicePrinter.showInvoicePreview(context, sale, items, returnData, returnItems);
    }
  }
  
  Future<bool> _isPartialReturn(Sale sale, Return? returnData) async {
    if (returnData == null) return false;
    
    final saleItems = await widget.database.getSaleItems(sale.id);
    final returnItems = await widget.database.getReturnItems(returnData.id);
    
    // Check if all items were returned with full quantities
    if (returnItems.length != saleItems.length) return true;
    
    for (var returnItem in returnItems) {
      final saleItem = saleItems.firstWhere((si) => si.itemId == returnItem.itemId);
      if (returnItem.qty != saleItem.qty) return true;
    }
    
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('أرشيف المبيعات'),
      ),
      body: StreamBuilder<List<Sale>>(
        stream: widget.database.watchAllSales(),
        builder: (context, salesSnapshot) {
          if (salesSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!salesSnapshot.hasData || salesSnapshot.data!.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.archive, size: 64, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('لا توجد مبيعات', style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }
          
          return StreamBuilder<List<Return>>(
            stream: widget.database.watchAllReturns(),
            builder: (context, returnsSnapshot) {
              final sales = salesSnapshot.data!;
              final returns = returnsSnapshot.data ?? [];
              final organizedSales = _organizeSales(sales);
              final returnsBySaleId = _mapReturns(returns);
              
              return ListView(
                children: organizedSales.entries.map((monthEntry) {
                    final monthKey = monthEntry.key;
                    final daysMap = monthEntry.value;
                    
                    return ExpansionTile(
                      title: Text(
                        monthKey,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text('${_countSalesInMonth(daysMap)} فاتورة'),
                      children: daysMap.entries.map((dayEntry) {
                        final dayKey = dayEntry.key;
                        final sales = dayEntry.value;
                        final dayTotal = sales.fold(0.0, (sum, sale) => sum + sale.total);
                        
                        return ExpansionTile(
                          title: Text(
                            _getArabicDayDate(DateTime.parse(dayKey)),
                          ),
                          subtitle: Text(
                            '${sales.length} فاتورة | الإجمالي: ${dayTotal.toStringAsFixed(2)} ج.م',
                          ),
                          children: sales.map((sale) {
                            final returnData = returnsBySaleId[sale.id];
                            final hasReturn = returnData != null;
                            
                            return FutureBuilder<bool>(
                              future: hasReturn ? _isPartialReturn(sale, returnData) : Future.value(false),
                              builder: (context, snapshot) {
                                final isPartial = snapshot.data ?? false;
                                
                                return ListTile(
                                  leading: Icon(
                                    hasReturn ? Icons.assignment_return : Icons.receipt,
                                    color: hasReturn ? Colors.red : Colors.green,
                                  ),
                                  title: Text('فاتورة #${sale.id}'),
                                  subtitle: Text(
                                    '${DateFormat('HH:mm').format(sale.date)} | ${sale.barcode}\n${sale.total.toStringAsFixed(2)} ج.م${sale.customerName != null ? ' - ${sale.customerName}' : ''}',
                                  ),
                                  trailing: hasReturn
                                      ? Chip(
                                          label: Text(isPartial ? 'مرتجع جزئي' : 'مرتجع'),
                                          backgroundColor: isPartial ? Colors.orange.shade100 : Colors.red.shade100,
                                        )
                                      : null,
                                  onTap: () => _viewInvoice(sale),
                                );
                              },
                            );
                          }).toList(),
                        );
                      }).toList(),
                    );
                  }).toList(),
                );
              },
            );
          },
        ),
    );
  }

  int _countSalesInMonth(Map<String, List<Sale>> daysMap) {
    return daysMap.values.fold(0, (sum, sales) => sum + sales.length);
  }
}
