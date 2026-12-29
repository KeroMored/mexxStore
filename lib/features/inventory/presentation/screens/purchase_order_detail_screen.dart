import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart' as drift;
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/label_printer.dart';

/// ✅ تفاصيل طلبية: ما وصل، وما تم بيعه منها، وتعديل أسعار الشراء
///
/// قاعدة أساسية: هذه الشاشة لا تُغيّر أي كمية ولا تزيد المخزون أبداً.
/// سطور الطلبية لقطة لما وصل، وتعديل سطر يُحدّث بيانات الصنف فقط.
class PurchaseOrderDetailScreen extends StatefulWidget {
  final AppDatabase database;
  final int purchaseId;

  const PurchaseOrderDetailScreen({
    super.key,
    required this.database,
    required this.purchaseId,
  });

  @override
  State<PurchaseOrderDetailScreen> createState() => _PurchaseOrderDetailScreenState();
}

class _PurchaseOrderDetailScreenState extends State<PurchaseOrderDetailScreen> {
  final _supplierController = TextEditingController();
  final _notesController = TextEditingController();

  Purchase? _order;
  List<PurchaseItem> _lines = [];
  final Map<int, int> _soldByLine = {};
  bool _isLoading = true;
  bool _isSavingHeader = false;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _supplierController.dispose();
    _notesController.dispose();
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

  Future<void> _saveHeader() async {
    final order = _order;
    if (order == null || _isSavingHeader) return;

    setState(() => _isSavingHeader = true);
    try {
      await widget.database.updatePurchase(
        order.toCompanion(true).copyWith(
          supplierName: drift.Value(_supplierController.text.trim()),
          notes: drift.Value(
            _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          ),
        ),
      );
      if (!mounted) return;
      setState(() {
        _order = order.copyWith(
          supplierName: _supplierController.text.trim(),
          notes: drift.Value(
            _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          ),
        );
        _hasChanges = true;
        _isSavingHeader = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ بيانات الطلبية'), backgroundColor: Colors.green),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingHeader = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل الحفظ: $e'), backgroundColor: Colors.red),
      );
    }
  }

  /// ✅ تعديل سطر: سعر الشراء وبيانات الصنف فقط
  /// لا يغيّر الكمية ولا يزيد المخزون ولا ينشئ سطراً جديداً
  Future<void> _editLine(PurchaseItem line) async {
    final costController =
        TextEditingController(text: line.costPrice > 0 ? line.costPrice.toStringAsFixed(2) : '');
    final nameController = TextEditingController(text: line.itemName);
    final colorController = TextEditingController(text: line.color ?? '');
    final sizeController = TextEditingController(text: line.size ?? '');
    final sellController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    Item? item;
    if (line.itemId != null) {
      item = await widget.database.getItemById(line.itemId!);
      if (!mounted) return;
      sellController.text = item != null ? item.price.toStringAsFixed(2) : '';
      if (item != null) {
        // نعرض بيانات الصنف الحالية، مع الحفاظ على لقطة الطلبية إن كانت مختلفة
        if (colorController.text.isEmpty) colorController.text = item.color ?? '';
        if (sizeController.text.isEmpty) sizeController.text = item.size ?? '';
      }
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تعديل: ${line.itemName}'),
        content: SizedBox(
          width: 480,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.amber.shade200),
                    ),
                    child: Text(
                      'الكمية الواردة ${line.qty} قطعة لا تتغيّر من هنا، '
                      'والمخزون لن يتأثر. التعديل يحدّث بيانات الصنف وسعر الشراء فقط.',
                      style: TextStyle(fontSize: 12, color: Colors.brown.shade800),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'اسم الصنف',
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
                          controller: costController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'سعر الشراء (لهذا الصنف)',
                            border: OutlineInputBorder(),
                            suffixText: 'ج.م',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: sellController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'سعر البيع',
                            border: OutlineInputBorder(),
                            suffixText: 'ج.م',
                            helperText: 'بيانات الصنف',
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return null;
                            final price = double.tryParse(v.trim());
                            if (price == null || price <= 0) return 'سعر غير صحيح';
                            return null;
                          },
                        ),
                      ),
                    ],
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
            icon: const Icon(Icons.save),
            label: const Text('حفظ'),
          ),
        ],
      ),
    );

    if (saved == true && _order != null) {
      final cost = double.tryParse(costController.text.trim()) ?? 0;
      final sell = double.tryParse(sellController.text.trim()) ?? 0;
      final name = nameController.text.trim();
      final color = colorController.text.trim();
      final size = sizeController.text.trim();

      try {
        await widget.database.transaction(() async {
          // 1) السطر نفسه (بدون أي تغيير في الكمية)
          await widget.database.updatePurchaseItem(
            line.toCompanion(true).copyWith(
              itemName: drift.Value(name),
              color: drift.Value(color.isEmpty ? null : color),
              size: drift.Value(size.isEmpty ? null : size),
              costPrice: drift.Value(cost),
              lineTotal: drift.Value(cost * line.qty),
            ),
          );

          // 2) بيانات الصنف في المخزن (بدون أي تغيير في الكمية)
          final currentItem =
              line.itemId == null ? null : await widget.database.getItemById(line.itemId!);
          if (currentItem != null) {
            await widget.database.updateItem(
              currentItem.toCompanion(true).copyWith(
                name: drift.Value(name),
                color: drift.Value(color.isEmpty ? null : color),
                size: drift.Value(size.isEmpty ? null : size),
                price: drift.Value(sell > 0 ? sell : currentItem.price),
                purchasePrice: drift.Value(cost > 0 ? cost : currentItem.purchasePrice),
                updatedAt: drift.Value(DateTime.now()),
              ),
            );
          }

          // 3) إجمالي الطلبية يُعاد حسابه من السطور
          final refreshed = await widget.database.getPurchaseItems(_order!.id);
          final total = refreshed.fold<double>(0, (sum, l) => sum + l.lineTotal);
          await widget.database.updatePurchase(
            _order!.toCompanion(true).copyWith(totalAmount: drift.Value(total)),
          );
        });

        if (!mounted) return;
        _hasChanges = true;
        await _load();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث بيانات الصنف'), backgroundColor: Colors.green),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل التعديل: $e'), backgroundColor: Colors.red),
        );
      }
    }

    costController.dispose();
    nameController.dispose();
    colorController.dispose();
    sizeController.dispose();
    sellController.dispose();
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

  @override
  Widget build(BuildContext context) {
    final order = _order;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        // لا شيء: القائمة تُحدّث نفسها عند الرجوع
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(order == null ? 'طلبية' : 'طلبية #${order.id}'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context, _hasChanges),
          ),
          actions: [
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
                        color: Colors.blue.shade50,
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
                                const Spacer(),
                                Text(
                                  '${_lines.length} صنف • $_totalQty قطعة',
                                  style: TextStyle(color: Colors.grey.shade700),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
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
                                const SizedBox(width: 12),
                                SizedBox(
                                  height: 44,
                                  child: ElevatedButton.icon(
                                    onPressed: _isSavingHeader ? null : _saveHeader,
                                    icon: const Icon(Icons.save),
                                    label: const Text('حفظ'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // ===== الأسطر =====
                      Expanded(
                        child: _lines.isEmpty
                            ? const Center(child: Text('لا توجد أصناف في هذه الطلبية'))
                            : ListView.builder(
                                padding: const EdgeInsets.all(12),
                                itemCount: _lines.length,
                                itemBuilder: (context, index) {
                                  final line = _lines[index];
                                  final soldRaw = _soldByLine[line.id] ?? 0;
                                  final sold = soldRaw < 0
                                      ? 0
                                      : (soldRaw > line.qty ? line.qty : soldRaw);
                                  final remaining = line.qty - sold;

                                  final variant = [
                                    if (line.color != null && line.color!.trim().isNotEmpty)
                                      line.color!.trim(),
                                    if (line.size != null && line.size!.trim().isNotEmpty)
                                      line.size!.trim(),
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
                                                  style: const TextStyle(
                                                      fontWeight: FontWeight.bold),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  [
                                                    'الكود: ${line.itemCode}',
                                                    if (variant.isNotEmpty) variant,
                                                  ].join(' • '),
                                                  style: TextStyle(
                                                      fontSize: 12, color: Colors.grey[700]),
                                                ),
                                              ],
                                            ),
                                          ),
                                          // وصل / اتباع / متبقي
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: Colors.grey.shade100,
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: Colors.grey.shade300),
                                            ),
                                            child: Text(
                                              'وصل ${line.qty} • اتباع $sold • متبقي $remaining',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          SizedBox(
                                            width: 120,
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.end,
                                              children: [
                                                Text(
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
                                                Text(
                                                  'الإجمالي: ${line.lineTotal.toStringAsFixed(2)}',
                                                  style: TextStyle(
                                                      fontSize: 11, color: Colors.grey[700]),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          IconButton(
                                            tooltip: 'تعديل بيانات الصنف وسعر الشراء',
                                            icon: const Icon(Icons.edit, color: Colors.blue),
                                            onPressed: () => _editLine(line),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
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
                                'هذه الطلبية سجل لما وصل: تعديل الأسعار أو بيانات الصنف لا يغيّر الكميات ولا المخزون.',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                              ),
                            ),
                            Text(
                              'إجمالي التكلفة: ${_total.toStringAsFixed(2)} ج.م',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.green.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
