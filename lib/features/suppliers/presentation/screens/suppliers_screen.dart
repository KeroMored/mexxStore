import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/design/app_components.dart';
import '../../../../core/design/app_tokens.dart';
import '../../../../core/utils/dialog_utils.dart';
import 'supplier_detail_screen.dart';

/// ✅ سجل الموردين: كل اسم مورد مع إجمالي الشراء والمدفوع والباقي
class SuppliersScreen extends StatefulWidget {
  final AppDatabase database;

  const SuppliersScreen({super.key, required this.database});

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<SupplierSummary> _suppliers = [];
  bool _isLoading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final rows = await widget.database.getSupplierSummaries();
    if (!mounted) return;
    setState(() {
      _suppliers = rows;
      _isLoading = false;
    });
  }

  List<SupplierSummary> get _filtered {
    final q = _query.trim();
    if (q.isEmpty) return _suppliers;
    return _suppliers
        .where((s) => s.name.contains(q) || (s.phone ?? '').contains(q))
        .toList();
  }

  double get _totalRemaining =>
      _suppliers.fold(0.0, (sum, s) => sum + (s.remaining > 0 ? s.remaining : 0));

  Future<void> _addSupplier() async {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();

    final saved = await showOwnedDialog<bool>(
      context: context,
      controllers: [nameController, phoneController],
      builder: (ctx) => AlertDialog(
        title: const Text('مورد جديد'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'اسم المورد',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.local_shipping_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'التليفون (اختياري)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppPalette.brand),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );

    if (saved != true) return;
    final name = nameController.text.trim();
    if (name.isEmpty) return;
    await widget.database.ensureSupplier(name, phone: phoneController.text);
    await _load();
  }

  Future<void> _openSupplier(SupplierSummary supplier) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SupplierDetailScreen(
          database: widget.database,
          supplierId: supplier.id,
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _filtered;

    return Scaffold(
      appBar: AppBar(
        title: AppPageTitle(
          title: 'الموردين',
          subtitle: 'عدد الموردين: ${_suppliers.length}',
        ),
        actions: [
          AppBarAction(
            icon: Icons.refresh,
            label: 'تحديث',
            onPressed: _load,
          ),
          const SizedBox(width: AppSpace.sm),
          AppBarPrimaryAction(
            icon: Icons.add,
            label: 'مورد جديد',
            onPressed: _addSupplier,
          ),
          const SizedBox(width: AppSpace.xl),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.md),
            child: Row(
              children: [
                Expanded(
                  child: AppSearchField(
                    controller: _searchController,
                    hint: 'ابحث باسم المورد أو التليفون...',
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                if (_totalRemaining > 0)
                  AppBadge(
                    label:
                        'إجمالي الباقي للموردين: ${_totalRemaining.toStringAsFixed(2)} ج.م',
                    tone: AppBadgeTone.danger,
                    icon: Icons.account_balance_wallet_outlined,
                  ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : rows.isEmpty
                    ? AppEmptyState(
                        icon: Icons.local_shipping_outlined,
                        title: _query.trim().isEmpty
                            ? 'لا يوجد موردين بعد'
                            : 'مفيش مورد بالاسم ده',
                        subtitle: _query.trim().isEmpty
                            ? 'أول ما تسجّل طلبية باسم مورد، هيتضاف هنا لوحده.'
                            : 'جرّب اسم تاني أو أضف مورد جديد.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(
                            AppSpace.lg, 0, AppSpace.lg, AppSpace.lg),
                        itemCount: rows.length,
                        itemBuilder: (context, index) =>
                            _buildSupplierRow(rows[index]),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildSupplierRow(SupplierSummary supplier) {
    final hasDebt = supplier.remaining > 0.005;
    final last = supplier.lastDate == null
        ? 'لا يوجد تعامل بعد'
        : DateFormat('d MMMM yyyy', 'ar').format(supplier.lastDate!);

    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      onTap: () => _openSupplier(supplier),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppPalette.brandTint,
              borderRadius: AppRadius.mdAll,
            ),
            child: Text(
              supplier.name.trim().isEmpty
                  ? '؟'
                  : supplier.name.trim().characters.first,
              style: const TextStyle(
                color: AppPalette.brandDeep,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  supplier.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${supplier.phone == null || supplier.phone!.trim().isEmpty ? 'بدون تليفون' : supplier.phone} • آخر تعامل: $last',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.muted,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          AppBadge(
            label: supplier.orders == 1 ? 'طلبية واحدة' : '${supplier.orders} طلبيات',
            tone: AppBadgeTone.neutral,
            icon: Icons.receipt_long_outlined,
          ),
          const SizedBox(width: AppSpace.sm),
          AppBadge(
            label: 'شراء: ${supplier.total.toStringAsFixed(2)} ج.م',
            tone: AppBadgeTone.neutral,
          ),
          const SizedBox(width: AppSpace.sm),
          AppBadge(
            label: hasDebt
                ? 'باقي: ${supplier.remaining.toStringAsFixed(2)} ج.م'
                : 'مسدد بالكامل',
            tone: hasDebt ? AppBadgeTone.danger : AppBadgeTone.success,
            icon: hasDebt
                ? Icons.account_balance_wallet_outlined
                : Icons.check_circle_outline,
          ),
          const SizedBox(width: AppSpace.sm),
          const Icon(Icons.arrow_forward_ios, size: 14, color: AppPalette.muted),
        ],
      ),
    );
  }
}
