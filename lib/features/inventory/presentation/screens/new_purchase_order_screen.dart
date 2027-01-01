import 'package:flutter/material.dart';
import '../../../../core/design/app_tokens.dart';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart' as drift;
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/dialog_utils.dart';
import '../../../../core/utils/label_printer.dart';

/// ✅ سطر داخل طلبية جديدة (قبل الحفظ)
class OrderLineDraft {
  int? itemId; // null = منتج جديد لم يُحفظ بعد
  String itemCode;
  String name;
  String? color;
  String? size;
  double sellPrice;
  int qty;
  final bool isNew;
  final TextEditingController costController;

  OrderLineDraft({
    this.itemId,
    required this.itemCode,
    required this.name,
    this.color,
    this.size,
    required this.sellPrice,
    required this.qty,
    this.isNew = false,
    String cost = '',
  }) : costController = TextEditingController(text: cost);

  double get cost => double.tryParse(costController.text.trim()) ?? 0;

  double get lineTotal => cost * qty;

  String get variantLabel {
    final parts = <String>[
      if (color != null && color!.trim().isNotEmpty) color!.trim(),
      if (size != null && size!.trim().isNotEmpty) size!.trim(),
    ];
    return parts.join(' / ');
  }

  void dispose() => costController.dispose();
}

/// ✅ شاشة إنشاء طلبية: إدخال البضاعة الواردة (منتجات موجودة أو جديدة)
class NewPurchaseOrderScreen extends StatefulWidget {
  final AppDatabase database;
  final User currentUser;

  const NewPurchaseOrderScreen({
    super.key,
    required this.database,
    required this.currentUser,
  });

  @override
  State<NewPurchaseOrderScreen> createState() => _NewPurchaseOrderScreenState();
}

class _NewPurchaseOrderScreenState extends State<NewPurchaseOrderScreen> {
  final _supplierController = TextEditingController();
  final _paidController = TextEditingController();
  final _notesController = TextEditingController();
  List<Supplier> _suppliers = [];
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  final List<OrderLineDraft> _lines = [];
  List<Item> _results = [];
  bool _isSearching = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadSuppliers();
    _supplierController.addListener(_onSupplierTextChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  /// ✅ اقتراحات الموردين المحفوظين
  Future<void> _loadSuppliers() async {
    final rows = await widget.database.getAllSuppliers();
    if (!mounted) return;
    setState(() => _suppliers = rows);
  }

  void _onSupplierTextChanged() {
    if (mounted) setState(() {});
  }

  List<Supplier> get _supplierSuggestions {
    final q = _supplierController.text.trim();
    if (q.isEmpty) return const [];
    final lower = q.toLowerCase();
    return _suppliers
        .where((s) => s.name.toLowerCase().contains(lower))
        .take(5)
        .toList();
  }

  double get _paidNow {
    final value = double.tryParse(_paidController.text.trim());
    if (value == null || value <= 0) return 0;
    return value > _totalCost ? _totalCost : value;
  }

  @override
  void dispose() {
    _supplierController.removeListener(_onSupplierTextChanged);
    _supplierController.dispose();
    _paidController.dispose();
    _notesController.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  int get _totalQty => _lines.fold(0, (sum, line) => sum + line.qty);

  double get _totalCost => _lines.fold(0.0, (sum, line) => sum + line.lineTotal);

  Future<void> _search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() => _results = []);
      return;
    }

    setState(() => _isSearching = true);
    try {
      // ✅ باركود مطابق تماماً = إضافة مباشرة
      final exact = await widget.database.getItemByCode(q);
      if (exact != null) {
        _searchController.clear();
        setState(() {
          _results = [];
          _isSearching = false;
        });
        await _addExistingItem(exact);
        return;
      }

      final results = await widget.database.searchItems(q, limit: 50);
      if (!mounted) return;
      setState(() {
        _results = results;
        _isSearching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSearching = false);
      _showError('خطأ في البحث: $e');
    }
  }

  Future<void> _addExistingItem(Item item) async {
    final qty = await _askQuantity(
      title: item.name,
      subtitle: 'المتاح حالياً: ${item.stockQty} • السعر: ${item.price.toStringAsFixed(2)} ج.م',
    );
    if (qty == null || qty <= 0) return;

    setState(() {
      final index = _lines.indexWhere((l) => l.itemId == item.id && !l.isNew);
      if (index >= 0) {
        _lines[index].qty += qty;
      } else {
        _lines.add(OrderLineDraft(
          itemId: item.id,
          itemCode: item.code,
          name: item.name,
          color: item.color,
          size: item.size,
          sellPrice: item.price,
          qty: qty,
          cost: item.purchasePrice != null ? item.purchasePrice!.toStringAsFixed(2) : '',
        ));
      }
    });
    _searchFocus.requestFocus();
  }

  Future<int?> _askQuantity({required String title, String? subtitle, int initial = 1}) async {
    final controller = TextEditingController(text: initial.toString());
    final result = await showOwnedDialog<int>(
      context: context,
      controllers: [controller],
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (subtitle != null) ...[
              Text(subtitle, style: TextStyle(fontSize: 13, color: Colors.grey[700])),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'الكمية الواردة',
                border: OutlineInputBorder(),
                suffixText: 'قطعة',
              ),
              onSubmitted: (value) {
                final qty = int.tryParse(value);
                if (qty != null && qty > 0) Navigator.pop(ctx, qty);
              },
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              final qty = int.tryParse(controller.text.trim());
              if (qty == null || qty <= 0) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('أدخل كمية صحيحة أكبر من صفر'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              Navigator.pop(ctx, qty);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
    return result;
  }

  // ==================== منتج جديد ====================
  Future<void> _addNewProduct() async {
    final nameController = TextEditingController();
    final sellController = TextEditingController();
    final costController = TextEditingController();
    final qtyController = TextEditingController(text: '1');
    final formKey = GlobalKey<FormState>();

    String? selectedColor;
    String? selectedSize;

    List<AvailableColor> colors = [];
    List<AvailableSize> sizes = [];
    try {
      colors = await widget.database.getAllColors();
      sizes = await widget.database.getAllSizes();
    } catch (_) {
      // لو فشل تحميل القوائم نكمل بلا قوائم
    }

    if (!mounted) {
      nameController.dispose();
      sellController.dispose();
      costController.dispose();
      qtyController.dispose();
      return;
    }

    final created = await showOwnedDialog<bool>(
      context: context,
      controllers: [nameController, sellController, costController, qtyController],
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.add_box, color: Colors.green),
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
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedColor,
                              decoration: const InputDecoration(
                                labelText: 'اللون',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.palette, color: Colors.purple),
                              ),
                              items: [
                                const DropdownMenuItem<String>(value: null, child: Text('-- بدون --')),
                                ...colors.map(
                                  (c) => DropdownMenuItem<String>(
                                    value: c.colorName,
                                    child: Text(c.colorName),
                                  ),
                                ),
                              ],
                              onChanged: (value) => setDialogState(() => selectedColor = value),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedSize,
                              decoration: const InputDecoration(
                                labelText: 'المقاس',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.straighten, color: Colors.orange),
                              ),
                              items: [
                                const DropdownMenuItem<String>(value: null, child: Text('-- بدون --')),
                                ...sizes.map(
                                  (s) => DropdownMenuItem<String>(
                                    value: s.sizeName,
                                    child: Text(s.sizeName),
                                  ),
                                ),
                              ],
                              onChanged: (value) => setDialogState(() => selectedSize = value),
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
                label: const Text('إضافة للطلبية'),
              ),
            ],
          );
        },
      ),
    );

    if (created == true) {
      final qty = int.tryParse(qtyController.text.trim()) ?? 0;
      setState(() {
        _lines.add(OrderLineDraft(
          itemId: null,
          itemCode: '',
          name: nameController.text.trim(),
          color: selectedColor,
          size: selectedSize,
          sellPrice: double.tryParse(sellController.text.trim()) ?? 0,
          qty: qty,
          isNew: true,
          cost: costController.text.trim(),
        ));
      });
    }

  }

  void _removeLine(int index) {
    setState(() {
      _lines[index].dispose();
      _lines.removeAt(index);
    });
  }

  Future<void> _editQty(int index) async {
    final line = _lines[index];
    final qty = await _askQuantity(title: line.name, initial: line.qty);
    if (qty == null || qty <= 0) return;
    setState(() => _lines[index].qty = qty);
  }

  // ==================== الحفظ ====================
  Future<void> _save({required bool printAfter}) async {
    if (_isSaving) return;

    if (_lines.isEmpty) {
      _showError('أضف أصنافاً للطلبية أولاً');
      return;
    }

    for (final line in _lines) {
      if (line.qty <= 0) {
        _showError('كمية "${line.name}" غير صحيحة');
        return;
      }
      if (line.isNew && line.sellPrice <= 0) {
        _showError('سعر بيع "${line.name}" مطلوب');
        return;
      }
    }

    setState(() => _isSaving = true);

    try {
      final purchaseId = await widget.database.transaction(() async {
        // ✅ 1) إنشاء المنتجات الجديدة أولاً (بدون أي كمية، الكمية تُضاف مع الطلبية)
        for (final line in _lines.where((l) => l.isNew)) {
          var code = await widget.database.generateUniqueItemCode();
          var inserted = false;
          Object? lastError;

          for (var attempt = 0; attempt < 5 && !inserted; attempt++) {
            try {
              line.itemId = await widget.database.insertItem(
                ItemsCompanion.insert(
                  code: code,
                  name: line.name.trim(),
                  color: drift.Value(line.color),
                  size: drift.Value(line.size),
                  price: line.sellPrice,
                  purchasePrice: drift.Value(line.cost > 0 ? line.cost : null),
                  stockQty: const drift.Value(0),
                  updatedAt: drift.Value(DateTime.now()),
                ),
              );
              line.itemCode = code;
              inserted = true;
            } catch (e) {
              lastError = e;
              if (!e.toString().toLowerCase().contains('unique')) rethrow;
              code = await widget.database.generateUniqueItemCode();
            }
          }

          if (!inserted) {
            throw lastError ?? Exception('فشل إنشاء الصنف "${line.name}"');
          }
        }

        // ✅ 2) رأس الطلبية (اسم المورد الجديد بيتحفظ تلقائي في سجل الموردين)
        final supplierName = _supplierController.text.trim();
        final supplierId = await widget.database.ensureSupplier(supplierName);

        final id = await widget.database.insertPurchase(
          PurchasesCompanion.insert(
            supplierName: supplierName,
            supplierId: drift.Value(supplierId),
            paidAmount: drift.Value(_paidNow),
            totalAmount: _totalCost,
            notes: drift.Value(
              _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
            ),
            userId: drift.Value(widget.currentUser.id),
            date: DateTime.now(),
          ),
        );

        // ✅ 3) أسطر الطلبية + إضافة الكمية للمخزون
        for (final line in _lines) {
          await widget.database.insertPurchaseItem(
            PurchaseItemsCompanion.insert(
              purchaseId: id,
              itemId: drift.Value(line.itemId),
              itemCode: line.itemCode,
              itemName: line.name.trim(),
              color: drift.Value(line.color),
              size: drift.Value(line.size),
              qty: line.qty,
              costPrice: line.cost,
              lineTotal: line.lineTotal,
            ),
          );
          await widget.database.adjustStockQty(line.itemId!, line.qty);
        }

        return id;
      });

      if (!mounted) return;

      if (printAfter) {
        final labels = <LabelData>[];
        for (final line in _lines) {
          labels.addAll(
            LabelPrinter.repeat(
              LabelData(
                code: line.itemCode,
                name: line.name.trim(),
                variant: line.variantLabel.isEmpty ? null : line.variantLabel,
                price: line.sellPrice > 0 ? line.sellPrice : null,
              ),
              line.qty,
            ),
          );
        }
        await LabelPrinter.printLabels(context, labels);
      }

      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم حفظ الطلبية #$purchaseId'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      _showError('فشل حفظ الطلبية: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('طلبية جديدة'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: Text(
                DateFormat('yyyy-MM-dd HH:mm', 'ar').format(DateTime.now()),
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ===== بيانات الطلبية =====
          Container(
            padding: const EdgeInsets.all(12),
            color: AppPalette.brandTint,
            child: Column(
              children: [
                Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _supplierController,
                    decoration: const InputDecoration(
                      labelText: 'المورد (اكتب الاسم أو اختار من الاقتراحات)',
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
                  flex: 2,
                  child: TextField(
                    controller: _paidController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'المدفوع للمورد (اختياري)',
                      prefixIcon: Icon(Icons.payments_outlined),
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
                      labelText: 'ملاحظات (اختياري)',
                      prefixIcon: Icon(Icons.notes),
                      border: OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.white,
                      isDense: true,
                    ),
                  ),
                ),
              ],
                ),
                if (_supplierSuggestions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      children: _supplierSuggestions.map((supplier) {
                        final phone = (supplier.phone ?? '').trim();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () {
                                _supplierController.text = supplier.name;
                                setState(() {});
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                child: Row(
                                  children: [
                                    const Icon(Icons.local_shipping_outlined,
                                        size: 16, color: Colors.grey),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        supplier.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    if (phone.isNotEmpty)
                                      Text(
                                        phone,
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade600),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ),

          // ===== البحث / الإضافة =====
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocus,
                    decoration: const InputDecoration(
                      hintText: 'امسح الباركود أو ابحث عن صنف لإضافته للطلبية...',
                      prefixIcon: Icon(Icons.qr_code_scanner),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: _search,
                    onSubmitted: (value) {
                      if (value.trim().isNotEmpty) _search(value);
                    },
                  ),
                ),
                const SizedBox(width: 12),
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

          // ===== نتائج البحث =====
          if (_isSearching)
            const LinearProgressIndicator(minHeight: 2)
          else if (_results.isNotEmpty)
            Container(
              height: 180,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListView.builder(
                itemCount: _results.length,
                itemBuilder: (context, index) {
                  final item = _results[index];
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

          // ===== أسطر الطلبية =====
          Expanded(
            child: _lines.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.receipt_long, size: 64, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text(
                          'الطلبية فارغة',
                          style: TextStyle(fontSize: 18, color: Colors.grey),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'ابحث عن صنف موجود أو أضف منتجاً جديداً',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _lines.length,
                    itemBuilder: (context, index) {
                      final line = _lines[index];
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
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            line.name,
                                            style: const TextStyle(fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        if (line.isNew)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.teal.shade50,
                                              borderRadius: BorderRadius.circular(4),
                                              border: Border.all(color: Colors.teal.shade200),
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
                                        if (line.itemCode.isNotEmpty) 'الكود: ${line.itemCode}',
                                        if (line.variantLabel.isNotEmpty) line.variantLabel,
                                      ].join(' • '),
                                      style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                                    ),
                                  ],
                                ),
                              ),
                              // الكمية
                              InkWell(
                                onTap: () => _editQty(index),
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: AppPalette.brandTint,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: AppPalette.borderStrong),
                                  ),
                                  child: Text(
                                    '${line.qty}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppPalette.brandDeep,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              // سعر الشراء
                              SizedBox(
                                width: 130,
                                child: TextField(
                                  controller: line.costController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(decimal: true),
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
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 100,
                                child: Text(
                                  '${line.lineTotal.toStringAsFixed(2)} ج.م',
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                              IconButton(
                                tooltip: 'حذف السطر',
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => _removeLine(index),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // ===== الشريط السفلي =====
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              border: Border(top: BorderSide(color: Colors.grey.shade300)),
            ),
            child: Row(
              children: [
                Text(
                  '${_lines.length} صنف • $_totalQty قطعة',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 24),
                Text(
                  'إجمالي التكلفة: ${_totalCost.toStringAsFixed(2)} ج.م',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade800,
                  ),
                ),
                const Spacer(),
                if (_isSaving)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: _isSaving || _lines.isEmpty ? null : () => _save(printAfter: false),
                    icon: const Icon(Icons.save),
                    label: const Text('حفظ الطلبية'),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: _isSaving || _lines.isEmpty ? null : () => _save(printAfter: true),
                    icon: const Icon(Icons.print),
                    label: const Text('حفظ وطباعة الباركود'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
