import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/design/app_components.dart';
import '../../../../core/design/app_tokens.dart';

/// ✅ سجل دفعات مورد: كل دفعة بتاريخها وقيمتها، والطلبيه اللي اتدفعت عليها.
/// الدفعات دي هي اللي بتتسجل لما تدوس «تسجيل دفعة»، ومجموعها = المدفوع.
class SupplierPaymentsScreen extends StatefulWidget {
  final AppDatabase database;
  final int supplierId;

  const SupplierPaymentsScreen({
    super.key,
    required this.database,
    required this.supplierId,
  });

  @override
  State<SupplierPaymentsScreen> createState() => _SupplierPaymentsScreenState();
}

class _SupplierPaymentsScreenState extends State<SupplierPaymentsScreen> {
  Supplier? _supplier;
  List<Purchase> _purchases = [];
  List<SupplierPayment> _payments = [];
  bool _isLoading = true;

  double get _total => _purchases.fold(0.0, (sum, p) => sum + p.totalAmount);
  double get _paid => _payments.fold(0.0, (sum, p) => sum + p.amount);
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
    final payments =
        await widget.database.getPaymentsBySupplier(widget.supplierId);
    if (!mounted) return;
    setState(() {
      _supplier = supplier;
      _purchases = purchases;
      _payments = payments;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final supplier = _supplier;

    return Scaffold(
      appBar: AppBar(
        title: AppPageTitle(
          title: 'سجل الدفعات',
          subtitle: supplier?.name ?? 'مورد',
        ),
        actions: [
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
                          value:
                              '${(_remaining > 0 ? _remaining : 0).toStringAsFixed(2)} ج.م',
                          icon: Icons.account_balance_wallet_outlined,
                          accent: _remaining > 0.005
                              ? AppPalette.brandDeep
                              : AppPalette.success,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.sm),
                  child: Row(
                    children: [
                      const Icon(Icons.payments_outlined,
                          size: 18, color: AppPalette.inkSoft),
                      const SizedBox(width: 6),
                      Text(
                        _payments.length == 1
                            ? 'دفعة واحدة'
                            : '${_payments.length} دفعات',
                        style: AppText.section,
                      ),
                      const Spacer(),
                      Text(
                        'كل دفعة بتاريخها',
                        style: AppText.muted,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _payments.isEmpty
                      ? const AppEmptyState(
                          icon: Icons.payments_outlined,
                          title: 'مفيش دفعات مسجّلة للمورد ده',
                          subtitle:
                              'لما تسجّل دفعة من صفحة المورد أو من الطلبية هتظهر هنا بتاريخها.',
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(
                              AppSpace.lg, 0, AppSpace.lg, AppSpace.lg),
                          itemCount: _payments.length,
                          itemBuilder: (context, index) =>
                              _buildPaymentCard(_payments[index]),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildPaymentCard(SupplierPayment payment) {
    final notes = (payment.notes ?? '').trim();

    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppPalette.success.withValues(alpha: 0.12),
              borderRadius: AppRadius.mdAll,
            ),
            child: const Icon(Icons.south_west,
                size: 18, color: AppPalette.success),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('d MMMM yyyy', 'ar').format(payment.date),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  notes.isEmpty
                      ? DateFormat('h:mm a', 'ar').format(payment.date)
                      : notes,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.muted,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          if (payment.purchaseId != null)
            AppBadge(
              label: 'طلبية #${payment.purchaseId}',
              tone: AppBadgeTone.neutral,
            ),
          const SizedBox(width: AppSpace.sm),
          Text(
            '${payment.amount.toStringAsFixed(2)} ج.م',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppPalette.success,
            ),
          ),
        ],
      ),
    );
  }
}
