import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/design/app_components.dart';
import '../../../../core/design/app_tokens.dart';
import '../../../../core/utils/dialog_utils.dart';
import '../../../inventory/presentation/screens/purchase_order_detail_screen.dart';
import 'supplier_payments_screen.dart';

/// ✅ صفحة مورد واحد: طلبياته، إجمالي الشراء، المدفوع، والباقي عليه
class SupplierDetailScreen extends StatefulWidget {
  final AppDatabase database;
  final int supplierId;

  const SupplierDetailScreen({
    super.key,
    required this.database,
    required this.supplierId,
  });

  @override
  State<SupplierDetailScreen> createState() => _SupplierDetailScreenState();
}

class _SupplierDetailScreenState extends State<SupplierDetailScreen> {
  Supplier? _supplier;
  List<Purchase> _purchases = [];
  bool _isLoading = true;

  double get _total => _purchases.fold(0.0, (sum, p) => sum + p.totalAmount);
  double get _paid => _purchases.fold(0.0, (sum, p) => sum + p.paidAmount);
  double get _remaining => _total - _paid;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final supplier = await widget.database.getSupplierById(widget.supplierId);
    final purchases =
        await widget.database.getPurchasesBySupplier(widget.supplierId);
    if (!mounted) return;
    setState(() {
      _supplier = supplier;
      _purchases = purchases;
      _isLoading = false;
    });
  }

  /// ✅ تسجيل دفعة على طلبية: الباقي بينقص بمقدارها
  Future<void> _recordPayment(Purchase order) async {
    final remaining = order.totalAmount - order.paidAmount;
    if (remaining <= 0.005) return;

    final amountController =
        TextEditingController(text: remaining.toStringAsFixed(2));

    final amount = await showOwnedDialog<double>(
      context: context,
      controllers: [amountController],
      builder: (ctx) => AlertDialog(
        title: Text('تسجيل دفعة — طلبية #${order.id}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'إجمالي الطلبية: ${order.totalAmount.toStringAsFixed(2)} ج.م',
              style: AppText.muted,
            ),
            Text(
              'المدفوع: ${order.paidAmount.toStringAsFixed(2)} ج.م',
              style: AppText.muted,
            ),
            Text(
              'الباقي: ${remaining.toStringAsFixed(2)} ج.م',
              style: const TextStyle(
                color: AppPalette.brandDeep,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amountController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'قيمة الدفعة (ج.م)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.payments_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              final value = double.tryParse(amountController.text.trim());
              if (value == null || value <= 0) return;
              Navigator.pop(ctx, value);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppPalette.brand),
            child: const Text('تسجيل'),
          ),
        ],
      ),
    );

    if (amount == null) return;
    await widget.database.recordSupplierPayment(
      purchase: order,
      amount: amount,
    );
    await _load();
  }

  Future<void> _openPayments() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SupplierPaymentsScreen(
          database: widget.database,
          supplierId: widget.supplierId,
        ),
      ),
    );
    await _load();
  }

  Future<void> _openOrder(Purchase order) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PurchaseOrderDetailScreen(
          database: widget.database,
          purchaseId: order.id,
          showSupplierPayments: true,
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final supplier = _supplier;

    return Scaffold(
      appBar: AppBar(
        title: AppPageTitle(
          title: supplier?.name ?? 'مورد',
          subtitle: supplier?.phone == null || supplier!.phone!.trim().isEmpty
              ? 'كل طلبيات المورد'
              : supplier.phone!,
        ),
        actions: [
          AppBarAction(
            icon: Icons.payments_outlined,
            label: 'سجل الدفعات',
            onPressed: _openPayments,
          ),
          AppBarAction(
            icon: Icons.refresh,
            label: 'تحديث',
            onPressed: _load,
          ),
          const SizedBox(width: AppSpace.xl),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // ===== الإجماليات =====
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppStat(
                          label: 'إجمالي الشراء',
                          value: '${_total.toStringAsFixed(2)} ج.م',
                          icon: Icons.shopping_bag_outlined,
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: AppStat(
                          label: 'المدفوع',
                          value: '${_paid.toStringAsFixed(2)} ج.م',
                          icon: Icons.check_circle_outline,
                          accent: AppPalette.success,
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: AppStat(
                          label: 'الباقي عليه',
                          value: '${(_remaining > 0 ? _remaining : 0).toStringAsFixed(2)} ج.م',
                          icon: Icons.account_balance_wallet_outlined,
                          accent: _remaining > 0.005
                              ? AppPalette.brandDeep
                              : AppPalette.success,
                        ),
                      ),
                    ],
                  ),
                ),

                // ===== الطلبيات =====
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.sm),
                  child: Row(
                    children: [
                      const Icon(Icons.receipt_long, size: 18, color: AppPalette.inkSoft),
                      const SizedBox(width: 6),
                      Text(
                        _purchases.length == 1
                            ? 'طلبية واحدة'
                            : '${_purchases.length} طلبيات',
                        style: AppText.section,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _purchases.isEmpty
                      ? const AppEmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: 'لا توجد طلبيات للمورد ده',
                          subtitle: 'أول ما تسجّل طلبية باسمه هتظهر هنا.',
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(
                              AppSpace.lg, 0, AppSpace.lg, AppSpace.lg),
                          itemCount: _purchases.length,
                          itemBuilder: (context, index) =>
                              _buildOrderCard(_purchases[index]),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildOrderCard(Purchase order) {
    final remaining = order.totalAmount - order.paidAmount;
    final settled = remaining <= 0.005;
    final notes = (order.notes ?? '').trim();

    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      onTap: () => _openOrder(order),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppPalette.surfaceSoft,
              borderRadius: AppRadius.mdAll,
            ),
            child: Text(
              '#${order.id}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppPalette.inkSoft,
              ),
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('d MMMM yyyy', 'ar').format(order.date),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.ink,
                  ),
                ),
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    notes,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.muted,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          AppBadge(
            label: 'إجمالي: ${order.totalAmount.toStringAsFixed(2)} ج.م',
            tone: AppBadgeTone.neutral,
          ),
          const SizedBox(width: AppSpace.sm),
          AppBadge(
            label: 'مدفوع: ${order.paidAmount.toStringAsFixed(2)} ج.م',
            tone: AppBadgeTone.success,
          ),
          const SizedBox(width: AppSpace.sm),
          AppBadge(
            label: settled
                ? 'مسدد'
                : 'باقي: ${remaining.toStringAsFixed(2)} ج.م',
            tone: settled ? AppBadgeTone.success : AppBadgeTone.danger,
          ),
          const SizedBox(width: AppSpace.sm),
          if (!settled)
            SizedBox(
              width: 132,
              height: 34,
              child: OutlinedButton.icon(
                onPressed: () => _recordPayment(order),
                icon: const Icon(Icons.payments_outlined, size: 16),
                label: const Text('تسجيل دفعة'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                  foregroundColor: AppPalette.brandDeep,
                  side: const BorderSide(color: AppPalette.brand),
                  textStyle: const TextStyle(
                    fontFamily: AppFont.family,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          const SizedBox(width: AppSpace.sm),
          const Icon(Icons.arrow_forward_ios, size: 14, color: AppPalette.muted),
        ],
      ),
    );
  }
}
