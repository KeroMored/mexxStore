import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/design/app_tokens.dart';
import 'new_purchase_order_screen.dart';
import 'purchase_order_detail_screen.dart';

/// ✅ صفحة «الطلبيات» داخل تبويب المخزن: كل الطلبيات مُصفّحة
class PurchaseOrdersScreen extends StatefulWidget {
  final AppDatabase database;
  final User currentUser;

  const PurchaseOrdersScreen({
    super.key,
    required this.database,
    required this.currentUser,
  });

  @override
  State<PurchaseOrdersScreen> createState() => _PurchaseOrdersScreenState();
}

class _PurchaseOrdersScreenState extends State<PurchaseOrdersScreen> {
  static const int _pageSize = 20;

  final ScrollController _scrollController = ScrollController();
  final List<Purchase> _orders = [];
  final Map<int, ({int lines, int qty})> _summaries = {};

  bool _isLoading = false;
  bool _hasMore = true;
  int _offset = 0;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent * 0.8) {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_isLoading) return;
    if (!reset && !_hasMore) return;

    setState(() => _isLoading = true);
    try {
      if (reset) {
        _offset = 0;
        _hasMore = true;
        _orders.clear();
        _summaries.clear();
      }

      final page = await widget.database.getPurchasesPaginated(
        limit: _pageSize,
        offset: _offset,
      );

      final ids = page.map((o) => o.id).toList();
      final summaries = await widget.database.getPurchaseSummaries(ids);

      if (!mounted) return;
      setState(() {
        _orders.addAll(page);
        _summaries.addAll(summaries);
        _offset += page.length;
        _hasMore = page.length == _pageSize;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل تحميل الطلبيات: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _openNewOrder() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => NewPurchaseOrderScreen(
          database: widget.database,
          currentUser: widget.currentUser,
        ),
      ),
    );
    if (saved == true) {
      await _load(reset: true);
    }
  }

  Future<void> _openOrder(Purchase order) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => PurchaseOrderDetailScreen(
          database: widget.database,
          purchaseId: order.id,
        ),
      ),
    );
    if (changed == true) {
      await _load(reset: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الطلبيات'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh),
            onPressed: () => _load(reset: true),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ElevatedButton.icon(
              onPressed: _openNewOrder,
              icon: const Icon(Icons.add),
              label: const Text('طلبية جديدة'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: _orders.isEmpty && !_isLoading
            ? ListView(
                children: [
                  const SizedBox(height: 120),
                  Icon(Icons.receipt_long, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  const Center(
                    child: Text(
                      'لا توجد طلبيات بعد',
                      style: TextStyle(fontSize: 18, color: Colors.grey),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Center(
                    child: Text(
                      'اضغط «طلبية جديدة» لتسجيل بضاعة واردة',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(12),
                itemCount: _orders.length + (_isLoading ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= _orders.length) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  final order = _orders[index];
                  final summary = _summaries[order.id];
                  final supplier = order.supplierName.trim();

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                        child: Text(
                          '#${order.id}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).primaryColor,
                          ),
                        ),
                      ),
                      title: Text(
                        supplier.isEmpty ? 'طلبية بدون مورد' : supplier,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _metaChip(Icons.inventory_2_outlined, _itemsLabel(summary?.lines ?? 0)),
                            _metaChip(Icons.widgets_outlined, _qtyLabel(summary?.qty ?? 0)),
                            _metaChip(Icons.event_outlined, DateFormat('d MMMM yyyy', 'ar').format(order.date)),
                            _metaChip(Icons.schedule, DateFormat('h:mm a', 'ar').format(order.date)),
                          ],
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${order.totalAmount.toStringAsFixed(2)} ج.م',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.arrow_forward_ios, size: 14),
                        ],
                      ),
                      onTap: () => _openOrder(order),
                    ),
                  );
                },
              ),
      ),
    );
  }

  /// ✅ «3 أصناف» / «صنفان» / «صنف واحد» - الرقم دايماً جنب كلمته
  String _itemsLabel(int count) {
    if (count == 1) return 'صنف واحد';
    if (count == 2) return 'صنفان';
    if (count >= 3 && count <= 10) return '$count أصناف';
    return '$count صنف';
  }

  /// ✅ «5 قطع» / «قطعتان» / «قطعة واحدة»
  String _qtyLabel(int count) {
    if (count == 1) return 'قطعة واحدة';
    if (count == 2) return 'قطعتان';
    if (count >= 3 && count <= 10) return '$count قطع';
    return '$count قطعة';
  }

  /// ✅ وحدة صغيرة منفصلة: أيقونة + نص عربي في برواز خفيف
  Widget _metaChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppPalette.surfaceSoft,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppPalette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppPalette.muted),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppPalette.inkSoft,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}
