import 'package:flutter/material.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/design/app_components.dart';
import '../../../../core/design/app_tokens.dart';
import 'shop_ledger_screen.dart';
import 'shops_screen.dart';
import 'transfer_screen.dart';

/// ✅ تبويب «صادر ووارد»: إجماليات + المحلات وأرصدتها
class TransfersHomeScreen extends StatefulWidget {
  final AppDatabase database;
  final User currentUser;

  const TransfersHomeScreen({
    super.key,
    required this.database,
    required this.currentUser,
  });

  @override
  State<TransfersHomeScreen> createState() => _TransfersHomeScreenState();
}

class _TransfersHomeScreenState extends State<TransfersHomeScreen> {
  List<Shop> _shops = [];
  Map<int, double> _balances = {};
  ({
    double outValue,
    double inValue,
    double outSelling,
    double inSelling,
    int qty,
  })? _totals;
  int _linesCount = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final shops = await widget.database.getAllShops(includeInactive: true);
      final balances = await widget.database.getShopBalances();
      final totals = await widget.database.getTransfersTotals();
      final lines = await widget.database.getTransferLinesCount();

      if (!mounted) return;
      setState(() {
        _shops = shops;
        _balances = balances;
        _totals = totals;
        _linesCount = lines;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل تحميل البيانات: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _openTransfer(String kind) async {
    if (_shops.where((s) => s.isActive).isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أضف محلاً أولاً من زر «المحلات»'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => TransferScreen(
          database: widget.database,
          currentUser: widget.currentUser,
          initialKind: kind,
        ),
      ),
    );
    if (saved == true) await _load();
  }

  Future<void> _openShops() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ShopsScreen(database: widget.database),
      ),
    );
    await _load();
  }

  Future<void> _openLedger(Shop shop) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ShopLedgerScreen(
          database: widget.database,
          shop: shop,
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final totals = _totals;
    final difference = (totals?.outValue ?? 0) - (totals?.inValue ?? 0);

    return Scaffold(
      appBar: AppBar(
        title: const AppPageTitle(
          title: 'صادر ووارد',
          subtitle: 'حركة البضاعة بين المحلات',
        ),
        actions: [
          AppBarAction(
            icon: Icons.store_outlined,
            label: 'المحلات',
            onPressed: _openShops,
          ),
          AppBarAction(
            icon: Icons.refresh,
            label: 'تحديث',
            onPressed: _load,
          ),
          const SizedBox(width: AppSpace.sm),
          ElevatedButton.icon(
            onPressed: () => _openTransfer('out'),
            icon: const Icon(Icons.north_east, size: 18),
            label: const Text('تحويل صادر'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPalette.warning,
              foregroundColor: Colors.white,
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          OutlinedButton.icon(
            onPressed: () => _openTransfer('in'),
            icon: const Icon(Icons.south_west, size: 18),
            label: const Text('تحويل وارد'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppPalette.success,
              side: const BorderSide(color: AppPalette.success),
            ),
          ),
          const SizedBox(width: AppSpace.xl),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                // ===== الإجماليات =====
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'الإجماليات (كل المحلات)',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _statCard(
                              'إجمالي الصادر',
                              totals?.outValue ?? 0,
                              totals?.outSelling ?? 0,
                              Colors.orange,
                              Icons.north_east,
                            ),
                            const SizedBox(width: 10),
                            _statCard(
                              'إجمالي الوارد',
                              totals?.inValue ?? 0,
                              totals?.inSelling ?? 0,
                              Colors.green,
                              Icons.south_west,
                            ),
                            const SizedBox(width: 10),
                            _statCard(
                              'الفرق (شراء)',
                              difference,
                              (totals?.outSelling ?? 0) - (totals?.inSelling ?? 0),
                              difference >= 0 ? AppPalette.brand : Colors.red,
                              Icons.compare_arrows,
                            ),
                            const SizedBox(width: 10),
                            _statCard(
                              'الأصناف',
                              _linesCount.toDouble(),
                              (totals?.qty ?? 0).toDouble(),
                              Colors.blueGrey,
                              Icons.inventory_2,
                              purchaseLabel: 'سطر',
                              sellingLabel: 'قطعة',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),
                const Text(
                  'المحلات',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),

                if (_shops.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(Icons.store_mall_directory,
                              size: 48, color: Colors.grey.shade400),
                          const SizedBox(height: 8),
                          const Text('لا توجد محلات بعد'),
                          const SizedBox(height: 4),
                          Text(
                            'اضغط «المحلات» لإضافة روم وتيتو وأي محل آخر',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ..._shops.map((shop) {
                    final balance = _balances[shop.id] ?? 0;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: shop.isActive
                              ? Theme.of(context).primaryColor.withValues(alpha: 0.1)
                              : Colors.grey.shade200,
                          child: Icon(
                            Icons.store,
                            color: shop.isActive
                                ? Theme.of(context).primaryColor
                                : Colors.grey,
                          ),
                        ),
                        title: Row(
                          children: [
                            Text(
                              shop.name,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            if (!shop.isActive) ...[
                              const SizedBox(width: 6),
                              const Text(
                                '(معطّل)',
                                style: TextStyle(fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          balance.abs() < 0.01
                              ? 'الحساب متساوي'
                              : balance > 0
                                  ? 'لك عنده ${balance.toStringAsFixed(2)} ج.م'
                                  : 'عليك له ${balance.abs().toStringAsFixed(2)} ج.م',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: balance > 0.01
                                ? Colors.green.shade700
                                : balance < -0.01
                                    ? Colors.red.shade700
                                    : Colors.grey,
                          ),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                        onTap: () => _openLedger(shop),
                      ),
                    );
                  }),
              ],
            ),
    );
  }

  Widget _statCard(
    String title,
    double purchase,
    double selling,
    Color color,
    IconData icon, {
    String purchaseLabel = 'شراء',
    String sellingLabel = 'بيع',
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Text(title, style: TextStyle(fontSize: 12, color: Colors.grey[700])),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              purchase.toStringAsFixed(2),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
            ),
            Text(
              '$purchaseLabel • $sellingLabel: ${selling.toStringAsFixed(0)}',
              style: TextStyle(fontSize: 10, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }
}
