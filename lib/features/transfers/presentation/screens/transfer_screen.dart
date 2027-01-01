import 'package:flutter/material.dart';
import '../../../../core/utils/barcode_input.dart';
import '../../../../core/design/app_tokens.dart';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart' as drift;
import '../../../../core/database/app_database.dart';
import '../../../../core/services/cost_visibility.dart';
import '../../../../core/utils/dialog_utils.dart';
import '../../../../core/utils/transfer_receipt_printer.dart';
import 'shops_screen.dart';

/// ✅ سطر داخل حركة صادر/وارد
class TransferLineDraft {
  final int itemId;
  final String code;
  final String name;
  final String? color;
  final String? size;
  final int availableStock;
  int qty;
  final TextEditingController purchaseController;
  final TextEditingController sellingController;

  TransferLineDraft({
    required this.itemId,
    required this.code,
    required this.name,
    this.color,
    this.size,
    required this.availableStock,
    required this.qty,
    required double purchasePrice,
    required double sellingPrice,
  })  : purchaseController = TextEditingController(
          text: purchasePrice > 0 ? purchasePrice.toStringAsFixed(2) : '',
        ),
        sellingController = TextEditingController(
          text: sellingPrice > 0 ? sellingPrice.toStringAsFixed(2) : '',
        );

  double get purchase => double.tryParse(purchaseController.text.trim()) ?? 0;

  double get selling => double.tryParse(sellingController.text.trim()) ?? 0;

  double get purchaseTotal => purchase * qty;

  double get sellingTotal => selling * qty;

  String get variantLabel => [
        if (color != null && color!.trim().isNotEmpty) color!.trim(),
        if (size != null && size!.trim().isNotEmpty) size!.trim(),
      ].join(' / ');

  void dispose() {
    purchaseController.dispose();
    sellingController.dispose();
  }
}

/// ✅ شاشة الصادر والوارد — مثل نقطة البيع:
/// اختيار الاتجاه والمحل، بحث/باركود، كمية، وأسعار قابلة للتعديل
class TransferScreen extends StatefulWidget {
  final AppDatabase database;
  final User currentUser;
  final String initialKind; // 'out' أو 'in'

  const TransferScreen({
    super.key,
    required this.database,
    required this.currentUser,
    this.initialKind = 'out',
  });

  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _notesController = TextEditingController();

  late String _kind;
  int? _shopId;
  List<Shop> _shops = [];
  final List<TransferLineDraft> _lines = [];
  List<Item> _results = [];
  bool _isSearching = false;
  bool _isSaving = false;

  bool get _isOut => _kind == 'out';

  @override
  void initState() {
    super.initState();
    _kind = widget.initialKind == 'in' ? 'in' : 'out';
    _loadShops();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    _notesController.dispose();
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  Future<void> _loadShops() async {
    try {
      final shops = await widget.database.getAllShops();
      if (!mounted) return;
      setState(() {
        _shops = shops;
        // ✅ لا نختار محلاً تلقائياً حتى لا تروح البضاعة لمحل غلط
        if (_shopId != null && !shops.any((s) => s.id == _shopId)) {
          _shopId = null;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _shops = []);
    }
  }

  int get _totalQty => _lines.fold(0, (sum, l) => sum + l.qty);

  double get _purchaseTotal => _lines.fold(0.0, (sum, l) => sum + l.purchaseTotal);

  double get _sellingTotal => _lines.fold(0.0, (sum, l) => sum + l.sellingTotal);

  Future<void> _search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() => _results = []);
      return;
    }

    setState(() => _isSearching = true);
    try {
      final exact = await widget.database.getItemByCode(q);
      if (exact != null) {
        _searchController.clear();
        setState(() {
          _results = [];
          _isSearching = false;
        });
        await _addItem(exact);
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

  Future<void> _addItem(Item item) async {
    // ✅ الصادر لا يمكن أن يتجاوز المتاح في المخزن
    if (_isOut && item.stockQty <= 0) {
      _showError('الصنف "${item.name}" غير متوفر في المخزن');
      return;
    }

    final qty = await _askQuantity(item);
    if (qty == null || qty <= 0) return;

    setState(() {
      final index = _lines.indexWhere((l) => l.itemId == item.id);
      if (index >= 0) {
        final line = _lines[index];
        final newQty = line.qty + qty;
        if (_isOut && newQty > line.availableStock) {
          _showError('الكمية المتاحة في المخزن: ${line.availableStock}');
          return;
        }
        line.qty = newQty;
      } else {
        _lines.add(TransferLineDraft(
          itemId: item.id,
          code: item.code,
          name: item.name,
          color: item.color,
          size: item.size,
          availableStock: item.stockQty,
          qty: qty,
          purchasePrice: item.purchasePrice ?? 0,
          sellingPrice: item.price,
        ));
      }
    });
    _searchFocus.requestFocus();
  }

  Future<int?> _askQuantity(Item item) async {
    final controller = TextEditingController(text: '1');
    final result = await showOwnedDialog<int>(
      context: context,
      controllers: [controller],
      builder: (ctx) => AlertDialog(
        title: Text(item.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CostAware(
              builder: (context, visible) => Text(
                'المتاح في المخزن: ${item.stockQty}'
                '${item.purchasePrice != null ? ' • الشراء: ${visible ? item.purchasePrice!.toStringAsFixed(2) : CostVisibility.mask}' : ''}'
                ' • البيع: ${item.price.toStringAsFixed(2)}',
                style: TextStyle(fontSize: 12, color: Colors.grey[700]),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: _isOut ? 'الكمية الصادرة' : 'الكمية الواردة',
                border: const OutlineInputBorder(),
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

  Future<void> _editQty(int index) async {
    final line = _lines[index];
    final controller = TextEditingController(text: line.qty.toString());
    final qty = await showOwnedDialog<int>(
      context: context,
      controllers: [controller],
      builder: (ctx) => AlertDialog(
        title: Text(line.name),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'الكمية',
            border: OutlineInputBorder(),
            suffixText: 'قطعة',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value == null || value <= 0) return;
              Navigator.pop(ctx, value);
            },
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (qty == null || qty <= 0) return;
    if (_isOut && qty > line.availableStock) {
      _showError('الكمية المتاحة في المخزن: ${line.availableStock}');
      return;
    }
    setState(() => line.qty = qty);
  }

  void _removeLine(int index) {
    setState(() {
      _lines[index].dispose();
      _lines.removeAt(index);
    });
  }

  Future<void> _save({required bool printAfter}) async {
    if (_isSaving) return;
    if (_shopId == null) {
      _showError('اختر المحل أولاً');
      return;
    }
    if (_lines.isEmpty) {
      _showError('أضف أصنافاً للحركة أولاً');
      return;
    }
    for (final line in _lines) {
      if (line.qty <= 0) {
        _showError('كمية "${line.name}" غير صحيحة');
        return;
      }
      if (_isOut && line.qty > line.availableStock) {
        _showError('الكمية المتاحة في "${line.name}": ${line.availableStock}');
        return;
      }
    }

    setState(() => _isSaving = true);
    try {
      final transferId = await widget.database.transaction(() async {
        // ✅ الصادر: خصم من المخزون بعد التأكد من الكمية الفعلية
        for (final line in _lines) {
          if (_isOut) {
            final item = await widget.database.getItemById(line.itemId);
            if (item == null) {
              throw Exception('الصنف "${line.name}" غير موجود في المخزن');
            }
            if (item.stockQty < line.qty) {
              throw Exception(
                'الكمية المتاحة في "${line.name}" هي ${item.stockQty} فقط',
              );
            }
          }
        }

        final id = await widget.database.insertTransfer(
          TransfersCompanion.insert(
            shopId: _shopId!,
            kind: _kind,
            date: DateTime.now(),
            totalPurchaseValue: drift.Value(_purchaseTotal),
            totalSellingValue: drift.Value(_sellingTotal),
            totalQty: drift.Value(_totalQty),
            notes: drift.Value(
              _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
            ),
            userId: drift.Value(widget.currentUser.id),
          ),
        );

        await widget.database.insertTransferItems(
          _lines
              .map((line) => TransferItemsCompanion.insert(
                    transferId: id,
                    itemId: drift.Value(line.itemId),
                    itemCode: line.code,
                    itemName: line.name,
                    color: drift.Value(line.color),
                    size: drift.Value(line.size),
                    qty: line.qty,
                    purchasePrice: drift.Value(line.purchase),
                    sellingPrice: drift.Value(line.selling),
                    linePurchaseTotal: drift.Value(line.purchaseTotal),
                    lineSellingTotal: drift.Value(line.sellingTotal),
                  ))
              .toList(),
        );

        for (final line in _lines) {
          await widget.database.adjustStockQty(
            line.itemId,
            _isOut ? -line.qty : line.qty,
          );
        }

        return id;
      });

      if (!mounted) return;

      if (printAfter) {
        final transfer = await widget.database.getTransferById(transferId);
        final shop = await widget.database.getShopById(_shopId!);
        final items = await widget.database.getTransferItems(transferId);
        if (!mounted) return;
        if (transfer != null && shop != null) {
          await TransferReceiptPrinter.printReceipt(
            context,
            transfer: transfer,
            shop: shop,
            items: items,
          );
        }
      }

      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isOut ? 'تم تسجيل الصادر #$transferId' : 'تم تسجيل الوارد #$transferId'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      _showError(e.toString().replaceFirst('Exception: ', ''));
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
        title: Text(_isOut ? 'تحويل صادر' : 'تحويل وارد'),
        actions: [
          IconButton(
            tooltip: 'المحلات',
            icon: const Icon(Icons.store),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ShopsScreen(database: widget.database),
                ),
              );
              await _loadShops();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // ===== الاتجاه والمحل =====
          Container(
            padding: const EdgeInsets.all(12),
            color: _isOut ? Colors.orange.shade50 : Colors.green.shade50,
            child: Row(
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'out',
                      label: Text('صادر'),
                      icon: Icon(Icons.north_east),
                    ),
                    ButtonSegment(
                      value: 'in',
                      label: Text('وارد'),
                      icon: Icon(Icons.south_west),
                    ),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (value) {
                    setState(() => _kind = value.first);
                  },
                ),
                const SizedBox(width: 16),
                SizedBox(
                  width: 260,
                  child: DropdownButtonFormField<int>(
                    initialValue: _shopId,
                    decoration: const InputDecoration(
                      labelText: 'المحل',
                      prefixIcon: Icon(Icons.store),
                      border: OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.white,
                      isDense: true,
                    ),
                    items: _shops
                        .map((shop) => DropdownMenuItem<int>(
                              value: shop.id,
                              child: Text(shop.name),
                            ))
                        .toList(),
                    onChanged: (value) => setState(() => _shopId = value),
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
          ),

          // ===== البحث =====
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocus,
              inputFormatters: const [BarcodeInputFormatter()],
              decoration: const InputDecoration(
                hintText: 'امسح الباركود أو ابحث عن صنف...',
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
          if (_isSearching) const LinearProgressIndicator(minHeight: 2),
          if (_results.isNotEmpty)
            Container(
              height: 160,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListView.builder(
                itemCount: _results.length,
                itemBuilder: (context, index) {
                  final item = _results[index];
                  return ListTile(
                    dense: true,
                    leading: Icon(Icons.inventory_2, color: AppPalette.brand),
                    title: Text(item.name),
                    subtitle: CostAware(
                      builder: (context, visible) => Text(
                        'الكود: ${item.code} • المتاح: ${item.stockQty}'
                        ' • شراء: ${visible ? (item.purchasePrice?.toStringAsFixed(2) ?? '-') : CostVisibility.mask}'
                        ' • بيع: ${item.price.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    trailing: const Icon(Icons.add_circle, color: Colors.green),
                    onTap: () => _addItem(item),
                  );
                },
              ),
            ),

          // ===== الأسطر =====
          Expanded(
            child: _lines.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _isOut ? Icons.north_east : Icons.south_west,
                          size: 64,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _isOut ? 'لا يوجد صادر بعد' : 'لا يوجد وارد بعد',
                          style: const TextStyle(fontSize: 18, color: Colors.grey),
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
                                    Text(
                                      line.name,
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      [
                                        'الكود: ${line.code}',
                                        if (line.variantLabel.isNotEmpty) line.variantLabel,
                                        'المتاح: ${line.availableStock}',
                                      ].join(' • '),
                                      style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                                    ),
                                  ],
                                ),
                              ),
                              InkWell(
                                onTap: () => _editQty(index),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 8),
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
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 115,
                                child: TextField(
                                  controller: line.purchaseController,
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
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 115,
                                child: TextField(
                                  controller: line.sellingController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(decimal: true),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'سعر البيع',
                                    suffixText: 'ج.م',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 110,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${line.purchaseTotal.toStringAsFixed(2)} ج.م',
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      'بيع: ${line.sellingTotal.toStringAsFixed(2)}',
                                      style: TextStyle(fontSize: 11, color: Colors.grey[700]),
                                    ),
                                  ],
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
                  'قيمة الشراء: ${_purchaseTotal.toStringAsFixed(2)} ج.م',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade800,
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  'قيمة البيع: ${_sellingTotal.toStringAsFixed(2)} ج.م',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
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
                    label: const Text('حفظ الحركة'),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: _isSaving || _lines.isEmpty ? null : () => _save(printAfter: true),
                    icon: const Icon(Icons.print),
                    label: const Text('حفظ وطباعة الإيصال'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isOut ? Colors.orange.shade800 : Colors.green,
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
