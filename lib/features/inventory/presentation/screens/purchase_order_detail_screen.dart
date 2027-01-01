import 'package:flutter/material.dart';
import '../../../../core/design/app_tokens.dart';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart' as drift;
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/services/cost_visibility.dart';
import '../../../../core/utils/dialog_utils.dart';
import '../../../../core/utils/label_printer.dart';

/// ✅ سطر قابل للتعديل داخل الطلبية
/// original == null يعني سطر جديد يُضاف عند الحفظ
class _DraftLine {
  final PurchaseItem? original;
  int? itemId;
  String itemCode;
  String itemName;
  String? color;
  String? size;
  double sellPrice;
  bool isNewProduct;
  final TextEditingController qtyController;
  final TextEditingController costController;

  _DraftLine({
    this.original,
    this.itemId,
    required this.itemCode,
    required this.itemName,
    this.color,
    this.size,
    required this.sellPrice,
    this.isNewProduct = false,
    required int qty,
    required double cost,
  })  : qtyController = TextEditingController(text: qty.toString()),
        costController = TextEditingController(
          text: cost > 0 ? cost.toStringAsFixed(2) : '',
        );

  int get qty => int.tryParse(qtyController.text.trim()) ?? 0;

  double get cost => double.tryParse(costController.text.trim()) ?? 0;

  double get lineTotal => qty * cost;

  String get variantLabel {
    final parts = <String>[
      if (color != null && color!.trim().isNotEmpty) color!.trim(),
      if (size != null && size!.trim().isNotEmpty) size!.trim(),
    ];
    return parts.join(' / ');
  }

  void dispose() {
    qtyController.dispose();
    costController.dispose();
  }
}

/// ✅ تفاصيل طلبية: ما وصل، وما تم بيعه منها، وتعديل الطلبية بالكامل
///
/// - العرض: لقطة ما وصل + «وصل / اتباع / متبقي» مشتقة من المبيعات
/// - التعديل: كمية السطر، سعر الشراء، إضافة سطر، حذف سطر، المورد والملاحظات
///   مع تعديل المخزون بفرق الكمية فقط، وبنفس رقم الطلبية دائماً
class PurchaseOrderDetailScreen extends StatefulWidget {
  final AppDatabase database;
  final int purchaseId;

  /// ✅ فلوس المورد (المدفوع / الباقي / تسجيل دفعة) تظهر فقط لما الدخول
  /// يكون من صفحة الموردين. الدخول من صفحة الطلبيات لا يعرضها.
  final bool showSupplierPayments;

  const PurchaseOrderDetailScreen({
    super.key,
    required this.database,
    required this.purchaseId,
    this.showSupplierPayments = false,
  });

  @override
  State<PurchaseOrderDetailScreen> createState() => _PurchaseOrderDetailScreenState();
}

class _PurchaseOrderDetailScreenState extends State<PurchaseOrderDetailScreen> {
  final _supplierController = TextEditingController();
  final _notesController = TextEditingController();
  final _searchController = TextEditingController();

  Purchase? _order;
  List<PurchaseItem> _lines = [];
  final Map<int, int> _soldByLine = {};
  bool _isLoading = true;
  bool _hasChanges = false;

  // ===== وضع التعديل =====
  bool _editing = false;
  bool _isSavingEdits = false;
  final List<_DraftLine> _drafts = [];
  final Set<int> _removedLineIds = {};
  List<Item> _searchResults = [];
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _supplierController.dispose();
    _notesController.dispose();
    _searchController.dispose();
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final order = await widget.database.getPurchaseById(widget.purchaseId);
      if (order == null) {
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('الطلبية غير موجودة'), backgroundColor: Colors.red),
          );
        }
        return;
      }

      final lines = await widget.database.getPurchaseItems(order.id);

      // ✅ الكميات المبيعة من كل سطر: مشتقة وقت العرض، غير محفوظة
      final sold = <int, int>{};
      for (final line in lines) {
        final itemId = line.itemId;
        if (itemId == null) {
          sold[line.id] = 0;
          continue;
        }
        try {
          final next = await widget.database.getNextPurchaseDateForItem(
            itemId,
            order.date,
            order.id,
          );
          sold[line.id] =
              await widget.database.getSoldQtyForItem(itemId, order.date, next);
        } catch (_) {
          sold[line.id] = 0;
        }
      }

      if (!mounted) return;
      setState(() {
        _order = order;
        _lines = lines;
        _soldByLine
          ..clear()
          ..addAll(sold);
        _supplierController.text = order.supplierName;
        _notesController.text = order.notes ?? '';
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل تحميل الطلبية: $e'), backgroundColor: Colors.red),
      );
    }
  }

  double get _total => _lines.fold(0.0, (sum, line) => sum + line.lineTotal);

  int get _totalQty => _lines.fold(0, (sum, line) => sum + line.qty);

  double get _draftTotal => _drafts.fold(0.0, (sum, line) => sum + line.lineTotal);

  int get _draftQty => _drafts.fold(0, (sum, line) => sum + line.qty);

  int _soldForLine(int lineId) {
    final sold = _soldByLine[lineId] ?? 0;
    return sold < 0 ? 0 : sold;
  }

  /// ✅ عرض للقراءة فقط (المورد / الملاحظات) في صفحة العرض.
  /// التعديل كله من صفحة التعديل وحدها.
  Widget _readOnlyField({
    required IconData icon,
    required String label,
    required String value,
  }) {
    final text = value.trim();
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: const OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
        isDense: true,
      ),
      child: Text(
        text.isEmpty ? '—' : text,
        style: const TextStyle(fontSize: 14),
      ),
    );
  }

  // ==================== وضع التعديل ====================
  void _startEditing() {
    for (final draft in _drafts) {
      draft.dispose();
    }
    _drafts
      ..clear()
      ..addAll(_lines.map((line) => _DraftLine(
            original: line,
            itemId: line.itemId,
            itemCode: line.itemCode,
            itemName: line.itemName,
            color: line.color,
            size: line.size,
            sellPrice: 0,
            qty: line.qty,
            cost: line.costPrice,
          )));
    _removedLineIds.clear();
    _searchController.clear();
    setState(() {
      _editing = true;
      _searchResults = [];
    });
  }

  void _cancelEditing() {
    for (final draft in _drafts) {
      draft.dispose();
    }
    _drafts.clear();
    _removedLineIds.clear();
    _searchController.clear();
    setState(() {
      _editing = false;
      _searchResults = [];
    });
  }

  void _removeDraft(int index) {
    final draft = _drafts[index];
    if (draft.original != null) {
      _removedLineIds.add(draft.original!.id);
    }
    draft.dispose();
    setState(() => _drafts.removeAt(index));
  }

  Future<void> _searchItems(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() => _searchResults = []);
      return;
    }

    setState(() => _isSearching = true);
    try {
      final results = await widget.database.searchItems(q, limit: 30);
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSearching = false);
    }
  }

  void _addExistingItem(Item item) {
    setState(() {
      _searchController.clear();
      _searchResults = [];
      _drafts.add(_DraftLine(
        itemId: item.id,
        itemCode: item.code,
        itemName: item.name,
        color: item.color,
        size: item.size,
        sellPrice: item.price,
        qty: 1,
        cost: item.purchasePrice ?? 0,
      ));
    });
  }

  Future<void> _addNewProduct() async {
    final nameController = TextEditingController();
    final colorController = TextEditingController();
    final sizeController = TextEditingController();
    final sellController = TextEditingController();
    final costController = TextEditingController();
    final qtyController = TextEditingController(text: '1');
    final formKey = GlobalKey<FormState>();

    final added = await showOwnedDialog<bool>(
      context: context,
      controllers: [
        nameController,
        colorController,
        sizeController,
        sellController,
        costController,
        qtyController,
      ],
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.add_box, color: Colors.teal),
            SizedBox(width: 8),
            Text('منتج جديد'),
          ],
        ),
        content: SizedBox(
          width: 460,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'اسم الصنف *',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.inventory_2),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: colorController,
                          decoration: const InputDecoration(
                            labelText: 'اللون',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: sizeController,
                          decoration: const InputDecoration(
                            labelText: 'المقاس',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: sellController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'سعر البيع *',
                            border: OutlineInputBorder(),
                            suffixText: 'ج.م',
                          ),
                          validator: (v) {
                            final price = double.tryParse(v?.trim() ?? '');
                            if (price == null || price <= 0) return 'سعر غير صحيح';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: costController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'سعر الشراء',
                            border: OutlineInputBorder(),
                            suffixText: 'ج.م',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: qtyController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'الكمية الواردة *',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.inventory),
                    ),
                    validator: (v) {
                      final qty = int.tryParse(v?.trim() ?? '');
                      if (qty == null || qty <= 0) return 'كمية غير صحيحة';
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton.icon(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(ctx, true);
            },
            icon: const Icon(Icons.check),
            label: const Text('إضافة'),
          ),
        ],
      ),
    );

    if (added == true) {
      setState(() {
        _drafts.add(_DraftLine(
          itemCode: '',
          itemName: nameController.text.trim(),
          color: colorController.text.trim().isEmpty ? null : colorController.text.trim(),
          size: sizeController.text.trim().isEmpty ? null : sizeController.text.trim(),
          sellPrice: double.tryParse(sellController.text.trim()) ?? 0,
          qty: int.tryParse(qtyController.text.trim()) ?? 1,
          cost: double.tryParse(costController.text.trim()) ?? 0,
          isNewProduct: true,
        ));
      });
    }

  }

  /// ✅ حفظ التعديلات: نفس الطلبية، بدون تكرار، والمخزون يتحرك بفرق الكمية فقط
  Future<void> _saveEdits() async {
    final order = _order;
    if (order == null || _isSavingEdits) return;

    if (_drafts.isEmpty) {
      _showError('لا يمكن أن تبقى الطلبية بدون أصناف. احذف الطلبية نفسها بدلاً من ذلك.');
      return;
    }

    for (final draft in _drafts) {
      if (draft.qty <= 0) {
        _showError('كمية "${draft.itemName}" غير صحيحة');
        return;
      }
      if (draft.isNewProduct && draft.sellPrice <= 0) {
        _showError('سعر بيع "${draft.itemName}" مطلوب');
        return;
      }
    }

    setState(() => _isSavingEdits = true);

    // الأسطر التي تغيّرت كميتها (أو أُضيفت) نحتاج تنبيه المستخدم لطباعة باركود
    final qtyChangedDrafts = <_DraftLine>[];

    try {
      await widget.database.transaction(() async {
        // ===== 1) الأسطر المحذوفة =====
        for (final lineId in _removedLineIds) {
          final original = _lines.firstWhere((l) => l.id == lineId);
          final sold = _soldForLine(lineId);
          if (sold > 0) {
            throw Exception(
              'لا يمكن حذف "${original.itemName}": تم بيع $sold قطعة منه',
            );
          }
          await widget.database.deletePurchaseItem(lineId);
          if (original.itemId != null) {
            await widget.database.adjustStockQty(original.itemId!, -original.qty);
          }
        }

        // ===== 2) الأسطر الموجودة =====
        for (final draft in _drafts.where((d) => d.original != null)) {
          final original = draft.original!;
          final sold = _soldForLine(original.id);

          if (draft.qty < sold) {
            throw Exception(
              'لا يمكن تقليل كمية "${original.itemName}" إلى ${draft.qty}: '
              'تم بيع $sold قطعة منها',
            );
          }

          final delta = draft.qty - original.qty;

          await widget.database.updatePurchaseItem(
            original.toCompanion(true).copyWith(
              itemName: drift.Value(draft.itemName),
              color: drift.Value(draft.color),
              size: drift.Value(draft.size),
              qty: drift.Value(draft.qty),
              costPrice: drift.Value(draft.cost),
              lineTotal: drift.Value(draft.lineTotal),
            ),
          );

          if (original.itemId != null) {
            // ✅ المخزون يتحرك بفرق الكمية فقط
            if (delta != 0) {
              await widget.database.adjustStockQty(original.itemId!, delta);
              qtyChangedDrafts.add(draft);
            }

            // ✅ بيانات الصنف في المخزن (بدون أي مساس بالكمية)
            final currentItem = await widget.database.getItemById(original.itemId!);
            if (currentItem != null) {
              await widget.database.updateItem(
                currentItem.toCompanion(true).copyWith(
                  name: drift.Value(draft.itemName),
                  color: drift.Value(draft.color),
                  size: drift.Value(draft.size),
                  price: drift.Value(
                      draft.sellPrice > 0 ? draft.sellPrice : currentItem.price),
                  purchasePrice: drift.Value(
                      draft.cost > 0 ? draft.cost : currentItem.purchasePrice),
                  updatedAt: drift.Value(DateTime.now()),
                ),
              );
            }
          }
        }

        // ===== 3) الأسطر الجديدة =====
        for (final draft in _drafts.where((d) => d.original == null)) {
          if (draft.itemId == null) {
            // منتج جديد: ننشئه بكود فريد
            var code = await widget.database.generateUniqueItemCode();
            var inserted = false;
            Object? lastError;

            for (var attempt = 0; attempt < 5 && !inserted; attempt++) {
              try {
                draft.itemId = await widget.database.insertItem(
                  ItemsCompanion.insert(
                    code: code,
                    name: draft.itemName,
                    color: drift.Value(draft.color),
                    size: drift.Value(draft.size),
                    price: draft.sellPrice,
                    purchasePrice: drift.Value(draft.cost > 0 ? draft.cost : null),
                    stockQty: const drift.Value(0),
                    updatedAt: drift.Value(DateTime.now()),
                  ),
                );
                draft.itemCode = code;
                inserted = true;
              } catch (e) {
                lastError = e;
                if (!e.toString().toLowerCase().contains('unique')) rethrow;
                code = await widget.database.generateUniqueItemCode();
              }
            }

            if (!inserted) {
              throw lastError ?? Exception('فشل إنشاء الصنف "${draft.itemName}"');
            }
          }

          await widget.database.insertPurchaseItem(
            PurchaseItemsCompanion.insert(
              purchaseId: order.id,
              itemId: drift.Value(draft.itemId),
              itemCode: draft.itemCode,
              itemName: draft.itemName,
              color: drift.Value(draft.color),
              size: drift.Value(draft.size),
              qty: draft.qty,
              costPrice: draft.cost,
              lineTotal: draft.lineTotal,
            ),
          );
          await widget.database.adjustStockQty(draft.itemId!, draft.qty);
          qtyChangedDrafts.add(draft);
        }

        // ===== 4) الرأس والإجمالي =====
        final refreshed = await widget.database.getPurchaseItems(order.id);
        final total = refreshed.fold<double>(0, (sum, l) => sum + l.lineTotal);
        // ✅ اسم المورد بعد التعديل يتوصل بسجل الموردين (ويتضاف لو جديد)
        final editedSupplierName = _supplierController.text.trim();
        final editedSupplierId = await widget.database.ensureSupplier(editedSupplierName);
        await widget.database.updatePurchase(
          order.toCompanion(true).copyWith(
            supplierName: drift.Value(editedSupplierName),
            supplierId: drift.Value(editedSupplierId),
            notes: drift.Value(
              _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
            ),
            totalAmount: drift.Value(total),
          ),
        );
      });

      if (!mounted) return;

      final printedLines = List<_DraftLine>.from(qtyChangedDrafts);
      _cancelEditing();
      _hasChanges = true;
      await _load();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ تعديلات الطلبية'),
          backgroundColor: Colors.green,
        ),
      );

      // ✅ لو تغيّرت كميات، نسأل عن طباعة الباركود بدل ما نسيبه يفقد ملصقات قديمة
      if (printedLines.isNotEmpty) {
        await _offerLabelReprint(printedLines);
      }
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isSavingEdits = false);
    }
  }

  /// ✅ تنبيه الباركود بعد تغيير الكميات
  /// الكود نفسه لا يتغيّر أبداً، لكن عدد الملصقات المطبوعة قد لا يطابق الكمية الجديدة
  Future<void> _offerLabelReprint(List<_DraftLine> changed) async {
    final names = changed.take(3).map((d) => d.itemName).join('، ');
    final more = changed.length > 3 ? ' و${changed.length - 3} صنف آخر' : '';

    final printNow = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.print, color: Colors.orange),
            SizedBox(width: 8),
            Text('باركود الكميات الجديدة'),
          ],
        ),
        content: Text(
          'تم تعديل كمية: $names$more.\n\n'
          'كود الباركود لم يتغيّر، فالملصقات القديمة تبقى صالحة للصنف نفسه، '
          'لكن عددها قد لا يطابق الكمية الجديدة في الطلبية.\n\n'
          'تحب نطبع باركود بالكميات الجديدة الآن؟',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لاحقاً')),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.print),
            label: const Text('طباعة'),
          ),
        ],
      ),
    );

    if (printNow == true && mounted) {
      final labels = <LabelData>[];
      for (final draft in changed) {
        labels.addAll(
          LabelPrinter.repeat(
            LabelData(
              code: draft.itemCode,
              name: draft.itemName,
              variant: draft.variantLabel.isEmpty ? null : draft.variantLabel,
              price: draft.sellPrice > 0 ? draft.sellPrice : null,
            ),
            draft.qty,
          ),
        );
      }
      await LabelPrinter.printLabels(context, labels);
    }
  }

  /// ✅ تسجيل دفعة للمورد على هذه الطلبية (الباقي بينقص)
  Future<void> _recordPayment() async {
    final order = _order;
    if (order == null) return;

    final remaining = order.totalAmount - order.paidAmount;
    if (remaining <= 0.005) return;

    final amountController = TextEditingController(text: remaining.toStringAsFixed(2));

    final amount = await showOwnedDialog<double>(
      context: context,
      controllers: [amountController],
      builder: (ctx) => AlertDialog(
        title: Text('تسجيل دفعة — طلبية #${order.id}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('إجمالي الطلبية: ${order.totalAmount.toStringAsFixed(2)} ج.م'),
            Text('المدفوع: ${order.paidAmount.toStringAsFixed(2)} ج.م'),
            Text(
              'الباقي: ${remaining.toStringAsFixed(2)} ج.م',
              style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.bold),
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

  /// ✅ سجل دفعات الطلبية: كل دفعة بتاريخها وقيمتها
  Future<void> _showPaymentHistory() async {
    final order = _order;
    if (order == null) return;

    final payments =
        await widget.database.getPaymentsByPurchase(order.id);
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('سجل الدفعات — طلبية #${order.id}'),
        content: SizedBox(
          width: 420,
          child: payments.isEmpty
              ? const Text('مفيش دفعات مسجّلة على الطلبية دي.')
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final payment in payments)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            const Icon(Icons.payments_outlined,
                                size: 16, color: Colors.green),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                DateFormat('d MMMM yyyy - h:mm a', 'ar')
                                    .format(payment.date),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            Text(
                              '${payment.amount.toStringAsFixed(2)} ج.م',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const Divider(),
                    Row(
                      children: [
                        const Text('إجمالي المدفوع',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                        const Spacer(),
                        Text(
                          '${order.paidAmount.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Future<void> _printLabels() async {
    final labels = <LabelData>[];
    for (final line in _lines) {
      final variant = [
        if (line.color != null && line.color!.trim().isNotEmpty) line.color!.trim(),
        if (line.size != null && line.size!.trim().isNotEmpty) line.size!.trim(),
      ].join(' / ');

      labels.addAll(
        LabelPrinter.repeat(
          LabelData(
            code: line.itemCode,
            name: line.itemName,
            variant: variant.isEmpty ? null : variant,
          ),
          line.qty,
        ),
      );
    }

    if (!mounted) return;
    await LabelPrinter.printLabels(context, labels);
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;

    return Scaffold(
      appBar: AppBar(
        title: Text(order == null ? 'طلبية' : 'طلبية #${order.id}'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (_editing) {
              _cancelEditing();
              return;
            }
            Navigator.pop(context, _hasChanges);
          },
        ),
        actions: _editing
            ? [
                TextButton.icon(
                  onPressed: _isSavingEdits ? null : _saveEdits,
                  icon: const Icon(Icons.save),
                  label: const Text('حفظ التعديلات'),
                ),
                TextButton(
                  onPressed: _isSavingEdits ? null : _cancelEditing,
                  child: const Text('إلغاء'),
                ),
              ]
            : [
                TextButton(
                  onPressed: order == null ? null : _startEditing,
                  child: const Text('تعديل الطلبية'),
                ),
                TextButton.icon(
                  onPressed: order == null ? null : _printLabels,
                  icon: const Icon(Icons.print),
                  label: const Text('طباعة الباركود'),
                ),
              ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : order == null
              ? const Center(child: Text('الطلبية غير موجودة'))
              : Column(
                  children: [
                    // ===== رأس الطلبية =====
                    Container(
                      padding: const EdgeInsets.all(12),
                      color: _editing ? Colors.orange.shade50 : AppPalette.brandTint,
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.event, size: 18, color: Colors.blueGrey),
                              const SizedBox(width: 6),
                              Text(
                                DateFormat('EEEE، d MMMM yyyy - HH:mm', 'ar').format(order.date),
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              if (_editing) ...[
                                const SizedBox(width: 10),
                                Container(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.shade100,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'وضع التعديل',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.orange.shade900,
                                    ),
                                  ),
                                ),
                              ],
                              const Spacer(),
                              Text(
                                _editing
                                    ? '${_drafts.length} صنف • $_draftQty قطعة'
                                    : '${_lines.length} صنف • $_totalQty قطعة',
                                style: TextStyle(color: Colors.grey.shade700),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (_editing)
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _supplierController,
                                    decoration: const InputDecoration(
                                      labelText: 'المورد',
                                      prefixIcon: Icon(Icons.local_shipping),
                                      border: OutlineInputBorder(),
                                      filled: true,
                                      fillColor: Colors.white,
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: _notesController,
                                    decoration: const InputDecoration(
                                      labelText: 'ملاحظات',
                                      prefixIcon: Icon(Icons.notes),
                                      border: OutlineInputBorder(),
                                      filled: true,
                                      fillColor: Colors.white,
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: _readOnlyField(
                                    icon: Icons.local_shipping,
                                    label: 'المورد',
                                    value: order.supplierName,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _readOnlyField(
                                    icon: Icons.notes,
                                    label: 'ملاحظات',
                                    value: order.notes ?? '',
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),

                    // ===== إضافة صنف (وضع التعديل) =====
                    if (_editing) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                decoration: const InputDecoration(
                                  hintText: 'ابحث بالكود أو الاسم لإضافة صنف للطلبية...',
                                  prefixIcon: Icon(Icons.search),
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                onChanged: _searchItems,
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              height: 44,
                              child: ElevatedButton.icon(
                                onPressed: _addNewProduct,
                                icon: const Icon(Icons.add_box),
                                label: const Text('منتج جديد'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.teal,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_isSearching) const LinearProgressIndicator(minHeight: 2),
                      if (_searchResults.isNotEmpty)
                        Container(
                          height: 150,
                          margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: ListView.builder(
                            itemCount: _searchResults.length,
                            itemBuilder: (context, index) {
                              final item = _searchResults[index];
                              final variant = [
                                if (item.color != null && item.color!.isNotEmpty) item.color!,
                                if (item.size != null && item.size!.isNotEmpty) item.size!,
                              ].join(' / ');
                              return ListTile(
                                dense: true,
                                leading: Icon(Icons.inventory_2, color: AppPalette.brand),
                                title: Text(item.name),
                                subtitle: Text(
                                  'الكود: ${item.code}'
                                  '${variant.isEmpty ? '' : ' • $variant'}'
                                  ' • السعر: ${item.price.toStringAsFixed(2)} ج.م'
                                  ' • المتاح: ${item.stockQty}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: const Icon(Icons.add_circle, color: Colors.green),
                                onTap: () => _addExistingItem(item),
                              );
                            },
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, size: 16, color: Colors.orange.shade800),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'الكمية هنا هي كمية الوصول. تغييرها يعدّل المخزون بالفرق فقط، '
                                'ولا يمكن تقليلها لأقل من الكمية المبيعة.',
                                style: TextStyle(fontSize: 11, color: Colors.orange.shade900),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // ===== الأسطر =====
                    Expanded(
                      child: _editing ? _buildEditList() : _buildViewList(),
                    ),

                    // ===== الإجمالي =====
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        border: Border(top: BorderSide(color: Colors.grey.shade300)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline, size: 18, color: Colors.grey),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _editing
                                  ? 'التعديل يحفظ بنفس رقم الطلبية: بدون تكرار، والإجمالي يُحسب من السطور.'
                                  : 'هذه الطلبية سجل لما وصل: تعديل الأسعار أو بيانات الصنف لا يغيّر الكميات ولا المخزون.',
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                            ),
                          ),
                          Text(
                            'إجمالي التكلفة: '
                            '${(_editing ? _draftTotal : _total).toStringAsFixed(2)} ج.م',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade800,
                            ),
                          ),
                          if (!_editing &&
                              _order != null &&
                              widget.showSupplierPayments) ...[
                            const SizedBox(width: 18),
                            Text(
                              'المدفوع: ${_order!.paidAmount.toStringAsFixed(2)} ج.م',
                              style: const TextStyle(fontSize: 13, color: Colors.black87),
                            ),
                            const SizedBox(width: 14),
                            Text(
                              'الباقي: ${(_order!.totalAmount - _order!.paidAmount).toStringAsFixed(2)} ج.م',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: (_order!.totalAmount - _order!.paidAmount) > 0.005
                                    ? Colors.red.shade700
                                    : Colors.green.shade800,
                              ),
                            ),
                            if ((_order!.totalAmount - _order!.paidAmount) > 0.005) ...[
                              const SizedBox(width: 12),
                              SizedBox(
                                height: 40,
                                child: OutlinedButton.icon(
                                  onPressed: _recordPayment,
                                  icon: const Icon(Icons.payments_outlined, size: 18),
                                  label: const Text('تسجيل دفعة'),
                                ),
                              ),
                            ],
                            const SizedBox(width: 10),
                            SizedBox(
                              height: 40,
                              child: TextButton.icon(
                                onPressed: _showPaymentHistory,
                                icon: const Icon(Icons.receipt_long, size: 18),
                                label: const Text('سجل الدفعات'),
                              ),
                            ),
                          ],
                          if (_editing) ...[
                            const SizedBox(width: 16),
                            SizedBox(
                              height: 44,
                              child: OutlinedButton.icon(
                                onPressed: _isSavingEdits ? null : _cancelEditing,
                                icon: const Icon(Icons.close),
                                label: const Text('إلغاء'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              height: 44,
                              child: ElevatedButton.icon(
                                onPressed: _isSavingEdits ? null : _saveEdits,
                                icon: _isSavingEdits
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Icon(Icons.save),
                                label: const Text('حفظ التعديلات'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildViewList() {
    if (_lines.isEmpty) {
      return const Center(child: Text('لا توجد أصناف في هذه الطلبية'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _lines.length,
      itemBuilder: (context, index) {
        final line = _lines[index];
        final soldRaw = _soldByLine[line.id] ?? 0;
        final sold = soldRaw < 0 ? 0 : (soldRaw > line.qty ? line.qty : soldRaw);
        final remaining = line.qty - sold;

        final variant = [
          if (line.color != null && line.color!.trim().isNotEmpty) line.color!.trim(),
          if (line.size != null && line.size!.trim().isNotEmpty) line.size!.trim(),
        ].join(' / ');

        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        line.itemName,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          'الكود: ${line.itemCode}',
                          if (variant.isNotEmpty) variant,
                        ].join(' • '),
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Text(
                    'وصل ${line.qty} • اتباع $sold • متبقي $remaining',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 120,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      CostText(
                        line.costPrice > 0
                            ? '${line.costPrice.toStringAsFixed(2)} ج.م'
                            : 'بدون سعر شراء',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: line.costPrice > 0
                              ? Colors.black87
                              : Colors.orange.shade800,
                        ),
                      ),
                      CostAware(
                        builder: (context, visible) => Text(
                          visible
                              ? 'الإجمالي: ${line.lineTotal.toStringAsFixed(2)}'
                              : 'الإجمالي: ${CostVisibility.mask}',
                          style: TextStyle(fontSize: 11, color: Colors.grey[700]),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEditList() {
    if (_drafts.isEmpty) {
      return const Center(
        child: Text('الطلبية بدون أصناف. أضف صنفاً قبل الحفظ.'),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _drafts.length,
      itemBuilder: (context, index) {
        final draft = _drafts[index];
        final sold = draft.original == null ? 0 : _soldForLine(draft.original!.id);

        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          color: draft.original == null ? Colors.teal.shade50 : null,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              draft.itemName,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (draft.original == null)
                            Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.teal.shade100,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'جديد',
                                style: TextStyle(fontSize: 11, color: Colors.teal),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (draft.itemCode.isNotEmpty) 'الكود: ${draft.itemCode}',
                          if (draft.variantLabel.isNotEmpty) draft.variantLabel,
                          if (sold > 0) 'مبيع منها: $sold',
                        ].join(' • '),
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                    ],
                  ),
                ),
                // الكمية
                SizedBox(
                  width: 90,
                  child: TextField(
                    controller: draft.qtyController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'الكمية',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                // سعر الشراء
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: draft.costController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'سعر الشراء',
                      suffixText: 'ج.م',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 100,
                  child: Text(
                    '${draft.lineTotal.toStringAsFixed(2)} ج.م',
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  tooltip: 'حذف السطر',
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => _removeDraft(index),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
