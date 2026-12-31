import 'package:flutter/material.dart';
import '../../../../core/design/app_tokens.dart';
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/services/cost_visibility.dart';
import '../../../../core/utils/transfer_receipt_printer.dart';

/// ✅ كشف حساب محل: الصادر له، الوارد منه، الرصيد، وإجماليات الشهر
class ShopLedgerScreen extends StatefulWidget {
  final AppDatabase database;
  final Shop shop;

  const ShopLedgerScreen({
    super.key,
    required this.database,
    required this.shop,
  });

  @override
  State<ShopLedgerScreen> createState() => _ShopLedgerScreenState();
}

class _ShopLedgerScreenState extends State<ShopLedgerScreen> {
  DateTime? _month; // null = كل الفترات
  List<Transfer> _transfers = [];
  ({
    double outValue,
    double inValue,
    double outSelling,
    double inSelling,
    int qty,
  })? _totals;
  int _linesCount = 0;
  double _balance = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month, 1);
    _load();
  }

  ({DateTime? from, DateTime? to}) get _range {
    final month = _month;
    if (month == null) return (from: null, to: null);
    return (from: month, to: DateTime(month.year, month.month + 1, 1));
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final range = _range;
      final transfers = await widget.database.getTransfers(
        shopId: widget.shop.id,
        from: range.from,
        to: range.to,
      );
      final totals = await widget.database.getTransfersTotals(
        shopId: widget.shop.id,
        from: range.from,
        to: range.to,
      );
      final linesCount = await widget.database.getTransferLinesCount(
        shopId: widget.shop.id,
        from: range.from,
        to: range.to,
      );
      final balances = await widget.database.getShopBalances();

      if (!mounted) return;
      setState(() {
        _transfers = transfers;
        _totals = totals;
        _linesCount = linesCount;
        _balance = balances[widget.shop.id] ?? 0;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل تحميل كشف الحساب: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _shiftMonth(int delta) {
    final month = _month;
    if (month == null) {
      final now = DateTime.now();
      setState(() => _month = DateTime(now.year, now.month + delta, 1));
    } else {
      setState(() => _month = DateTime(month.year, month.month + delta, 1));
    }
    _load();
  }

  String get _periodLabel {
    final month = _month;
    if (month == null) return 'كل الفترات';
    return DateFormat('MMMM yyyy', 'ar').format(month);
  }

  Future<void> _showDetails(Transfer transfer) async {
    final items = await widget.database.getTransferItems(transfer.id);
    if (!mounted) return;

    final isOut = transfer.kind == 'out';

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              isOut ? Icons.north_east : Icons.south_west,
              color: isOut ? Colors.orange : Colors.green,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text('${isOut ? 'صادر' : 'وارد'} #${transfer.id}'),
            ),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'التاريخ: ${DateFormat('yyyy-MM-dd HH:mm', 'ar').format(transfer.date)}',
                style: TextStyle(fontSize: 12, color: Colors.grey[700]),
              ),
              if ((transfer.notes ?? '').trim().isNotEmpty)
                Text(
                  'ملاحظات: ${transfer.notes}',
                  style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                ),
              const Divider(),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return ListTile(
                      dense: true,
                      title: Text(item.itemName),
                      subtitle: Text(
                        [
                          'الكود: ${item.itemCode}',
                          if ((item.color ?? '').isNotEmpty) item.color!,
                          if ((item.size ?? '').isNotEmpty) item.size!,
                        ].join(' • '),
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: CostAware(
                        builder: (context, visible) => Text(
                          visible
                              ? '${item.qty} × ${item.purchasePrice.toStringAsFixed(2)} = '
                                  '${item.linePurchaseTotal.toStringAsFixed(2)}'
                              : '${item.qty} × ${CostVisibility.mask}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('إجمالي الشراء: ${transfer.totalPurchaseValue.toStringAsFixed(2)} ج.م'),
                  Text('إجمالي البيع: ${transfer.totalSellingValue.toStringAsFixed(2)} ج.م'),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
          TextButton.icon(
            onPressed: () async {
              final shop = widget.shop;
              await TransferReceiptPrinter.printReceipt(
                context,
                transfer: transfer,
                shop: shop,
                items: items,
              );
            },
            icon: const Icon(Icons.print),
            label: const Text('طباعة الإيصال'),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              await _deleteTransfer(transfer, items);
            },
            icon: const Icon(Icons.delete_forever),
            label: const Text('إلغاء الحركة'),
          ),
        ],
      ),
    );
  }

  /// ✅ إلغاء حركة: ترجع الكمية بالضبط زي ما كانت
  Future<void> _deleteTransfer(Transfer transfer, List<TransferItem> items) async {
    final isOut = transfer.kind == 'out';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إلغاء الحركة'),
        content: Text(
          isOut
              ? 'سيتم إرجاع ${transfer.totalQty} قطعة إلى المخزن، وحذف الحركة من حساب المحل. متابعة؟'
              : 'سيتم خصم ${transfer.totalQty} قطعة من المخزن (لأنها كانت واردة) وحذف الحركة. متابعة؟',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إلغاء الحركة'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await widget.database.transaction(() async {
        for (final item in items) {
          if (item.itemId == null) continue;
          final dbItem = await widget.database.getItemById(item.itemId!);
          if (dbItem == null) continue;

          if (isOut) {
            // صادر: نرجّع الكمية للمخزن
            await widget.database.adjustStockQty(item.itemId!, item.qty);
          } else {
            // وارد: نخصم الكمية، ولا نسمح لو اتباع منها
            if (dbItem.stockQty < item.qty) {
              throw Exception(
                'لا يمكن إلغاء الوارد: تم بيع جزء من "${item.itemName}". '
                'المتاح حالياً ${dbItem.stockQty} من ${item.qty}',
              );
            }
            await widget.database.adjustStockQty(item.itemId!, -item.qty);
          }
        }

        await widget.database.deleteTransferItemsByTransferId(transfer.id);
        await widget.database.deleteTransfer(transfer.id);
      });

      if (!mounted) return;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إلغاء الحركة وإرجاع المخزون'), backgroundColor: Colors.green),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final totals = _totals;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.shop.name),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: Column(
        children: [
          // ===== الرصيد والفترة =====
          Container(
            padding: const EdgeInsets.all(12),
            color: AppPalette.brandTint,
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      _balance > 0.01
                          ? Icons.trending_up
                          : _balance < -0.01
                              ? Icons.trending_down
                              : Icons.balance,
                      color: _balance > 0.01
                          ? Colors.green
                          : _balance < -0.01
                              ? Colors.red
                              : Colors.blueGrey,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _balance > 0.01
                          ? 'لك عند ${widget.shop.name}: ${_balance.toStringAsFixed(2)} ج.م'
                          : _balance < -0.01
                              ? 'عليك لـ ${widget.shop.name}: ${_balance.abs().toStringAsFixed(2)} ج.م'
                              : 'الحساب متساوي مع ${widget.shop.name}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: _balance > 0.01
                            ? Colors.green.shade800
                            : _balance < -0.01
                                ? Colors.red.shade800
                                : Colors.blueGrey,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'الشهر السابق',
                      icon: const Icon(Icons.chevron_right),
                      onPressed: () => _shiftMonth(-1),
                    ),
                    Text(
                      _periodLabel,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      tooltip: 'الشهر التالي',
                      icon: const Icon(Icons.chevron_left),
                      onPressed: () => _shiftMonth(1),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('كل الفترات'),
                      selected: _month == null,
                      onSelected: (selected) {
                        setState(() => _month = selected
                            ? null
                            : DateTime(DateTime.now().year, DateTime.now().month, 1));
                        _load();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _totalCard(
                      'إجمالي الصادر',
                      totals?.outValue ?? 0,
                      totals?.outSelling ?? 0,
                      Colors.orange,
                    ),
                    const SizedBox(width: 10),
                    _totalCard(
                      'إجمالي الوارد',
                      totals?.inValue ?? 0,
                      totals?.inSelling ?? 0,
                      Colors.green,
                    ),
                    const SizedBox(width: 10),
                    _totalCard(
                      'الفرق (شراء)',
                      (totals?.outValue ?? 0) - (totals?.inValue ?? 0),
                      (totals?.outSelling ?? 0) - (totals?.inSelling ?? 0),
                      Colors.blueGrey,
                    ),
                    const SizedBox(width: 10),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Column(
                          children: [
                            Text(
                              'الأصناف / القطع',
                              style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                            ),
                            Text(
                              '$_linesCount / ${totals?.qty ?? 0}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ===== الحركات =====
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _transfers.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.swap_horiz, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              'لا توجد حركات في $_periodLabel',
                              style: const TextStyle(fontSize: 16, color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _transfers.length,
                        itemBuilder: (context, index) {
                          final transfer = _transfers[index];
                          final isOut = transfer.kind == 'out';

                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor:
                                    (isOut ? Colors.orange : Colors.green).shade50,
                                child: Icon(
                                  isOut ? Icons.north_east : Icons.south_west,
                                  color: isOut ? Colors.orange.shade800 : Colors.green.shade800,
                                  size: 20,
                                ),
                              ),
                              title: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: (isOut ? Colors.orange : Colors.green).shade100,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      isOut ? 'صادر' : 'وارد',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: isOut
                                            ? Colors.orange.shade900
                                            : Colors.green.shade900,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    DateFormat('yyyy-MM-dd HH:mm', 'ar').format(transfer.date),
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '#${transfer.id}',
                                    style: TextStyle(
                                        fontSize: 12, color: Colors.grey[600]),
                                  ),
                                ],
                              ),
                              subtitle: Text(
                                '${transfer.totalQty} قطعة'
                                ' • شراء: ${transfer.totalPurchaseValue.toStringAsFixed(2)}'
                                ' • بيع: ${transfer.totalSellingValue.toStringAsFixed(2)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                              onTap: () => _showDetails(transfer),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _totalCard(String title, double purchase, double selling, Color color) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 12, color: Colors.grey[700])),
              Text(
                '${purchase.toStringAsFixed(2)} ج.م',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                'بيع: ${selling.toStringAsFixed(2)}',
                style: TextStyle(fontSize: 11, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
