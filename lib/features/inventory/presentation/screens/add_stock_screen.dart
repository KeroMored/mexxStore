import 'package:flutter/material.dart';
import '../../../../core/utils/barcode_input.dart';
import '../../../../core/design/app_tokens.dart';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart' as drift;
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/barcode_printer.dart';
import '../../../../core/utils/validation_helper.dart';

class AddStockScreen extends StatefulWidget {
  final AppDatabase database;
  final User currentUser;

  const AddStockScreen({Key? key, required this.database, required this.currentUser}) : super(key: key);

  @override
  State<AddStockScreen> createState() => _AddStockScreenState();
}

class _AddStockScreenState extends State<AddStockScreen> {
  final List<StockItem> _items = [];
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;
  List<Item> _searchResults = [];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _searchItems(String query) async {
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    final results = await widget.database.searchItems(query);
    setState(() {
      _searchResults = results;
      _isSearching = false;
    });
  }

  void _addNewItem() {
    _showItemDialog();
  }

  void _addExistingItem(Item item) {
    final existingIndex = _items.indexWhere((si) => si.code == item.code);
    if (existingIndex != -1) {
      setState(() => _items[existingIndex].qty++);
    } else {
      setState(() {
        _items.add(StockItem(
          code: item.code,
          name: item.name,
          price: item.price,
          qty: 1,
          isNew: false,
          existingId: item.id,
        ));
      });
    }
    _searchController.clear();
    _searchResults = [];
  }

  void _showItemDialog({StockItem? item}) {
    final codeController = TextEditingController(text: item?.code ?? _generateBarcode());
    final nameController = TextEditingController(text: item?.name ?? '');
    final priceController = TextEditingController(text: item?.price.toString() ?? '');
    final qtyController = TextEditingController(text: item?.qty.toString() ?? '1');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item == null ? 'إضافة صنف جديد' : 'تعديل الصنف'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: codeController,
                  decoration: const InputDecoration(
                    labelText: 'الكود/الباركود',
                    border: OutlineInputBorder(),
                    helperText: 'سيتم توليده تلقائيًا',
                  ),
                  validator: (v) => (v?.isEmpty ?? true) ? 'مطلوب' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'اسم الصنف', border: OutlineInputBorder()),
                  validator: (v) => (v?.isEmpty ?? true) ? 'مطلوب' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: priceController,
                  decoration: const InputDecoration(labelText: 'السعر', border: OutlineInputBorder(), suffixText: 'ج.م'),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                  validator: (v) => (v?.isEmpty ?? true) ? 'مطلوب' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: qtyController,
                  decoration: const InputDecoration(labelText: 'الكمية', border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) => (v?.isEmpty ?? true) ? 'مطلوب' : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              if (item == null) {
                setState(() {
                  _items.add(StockItem(
                    code: codeController.text.trim(),
                    name: nameController.text.trim(),
                    price: double.parse(priceController.text),
                    qty: int.parse(qtyController.text),
                    isNew: true,
                  ));
                });
              } else {
                setState(() {
                  item.name = nameController.text.trim();
                  item.price = double.parse(priceController.text);
                  item.qty = int.parse(qtyController.text);
                });
              }
              Navigator.pop(context);
            },
            child: Text(item == null ? 'إضافة' : 'تحديث'),
          ),
        ],
      ),
    );
  }

  String _generateBarcode() {
    // Generate unique barcode: ITM + timestamp
    return 'ITM${DateTime.now().millisecondsSinceEpoch}';
  }

  void _updateQty(int index, int newQty) {
    if (newQty < 1) return;
    setState(() => _items[index].qty = newQty);
  }

  void _removeItem(int index) {
    setState(() => _items.removeAt(index));
  }

  Future<void> _submitStock() async {
    if (_items.isEmpty) {
      _showError('أضف أصناف أولاً');
      return;
    }

    try {
      // ✅ استخدام Transaction لمنع التداخل
      await widget.database.transaction(() async {
        for (final stockItem in _items) {
          if (stockItem.isNew) {
            // Add new item
            debugPrint('➕ إضافة صنف جديد: ${stockItem.name}, كمية: ${stockItem.qty}');
            
            await widget.database.insertItem(ItemsCompanion.insert(
              code: stockItem.code,
              name: stockItem.name,
              price: stockItem.price,
              stockQty: drift.Value(stockItem.qty),
            ));
          } else {
            // Update existing item
            final existing = await widget.database.getItemById(stockItem.existingId!);
            if (existing == null) {
              throw Exception('الصنف "${stockItem.name}" غير موجود!');
            }
            
            debugPrint('🔄 تحديث مخزون: ${existing.name}');
            debugPrint('   القديم: ${existing.stockQty}');
            debugPrint('   الإضافة: ${stockItem.qty}');
            
            // ✅ Safe addition with overflow check
            final newStock = ValidationHelper.safeAdd(existing.stockQty, stockItem.qty);
            if (newStock == null) {
              throw Exception('⚠️ خطأ: لا يمكن إضافة ${stockItem.qty} إلى مخزون "${existing.name}"\nالعملية ستسبب تجاوز الحد المسموح!\n\nالعملية ملغية لحماية بياناتك.');
            }
            
            debugPrint('   الجديد: $newStock');
            
            // ✅ CRITICAL: Validate before database write
            final dbWriteError = ValidationHelper.validateBeforeDbWrite(newStock, null);
            if (dbWriteError != null) {
              throw Exception('🚫 تم منع الكتابة في قاعدة البيانات:\n$dbWriteError\n\nالمخزون الحالي: ${existing.stockQty}\nمحاولة الإضافة: ${stockItem.qty}\nالنتيجة المرفوضة: $newStock');
            }
            
            debugPrint('   ✅ Validation passed - safe to write');
            
            await widget.database.updateItem(ItemsCompanion.insert(
              id: drift.Value(existing.id),
              code: existing.code,
              name: existing.name,
              price: existing.price,
              stockQty: drift.Value(newStock), // ✅ استخدام القيمة الآمنة والمفحوصة
              updatedAt: drift.Value(DateTime.now()),
            ));
            
            // ✅ Verify update
            final verifyItem = await widget.database.getItemById(existing.id);
            if (verifyItem == null) {
              throw Exception('⚠️ خطأ خطير: المنتج اختفى من قاعدة البيانات!');
            }
            
            if (verifyItem.stockQty != newStock) {
              throw Exception('🚫 فشل التحقق: المخزون لم يُحدَّث بشكل صحيح!\n\nالمتوقع: $newStock\nالفعلي: ${verifyItem.stockQty}\n\nتم إلغاء العملية بالكامل.');
            }
            
            // ✅ Double check for overflow after write
            if (ValidationHelper.isOverflowNumber(verifyItem.stockQty)) {
              throw Exception('🚨 خطأ خطير: تم اكتشاف رقم فاسد بعد الكتابة!\nالرقم: ${verifyItem.stockQty}\n\nسيتم إلغاء العملية بالكامل (Rollback).');
            }
            
            debugPrint('✅ تم التحديث والتحقق بنجاح: ${verifyItem.stockQty}');
          }
        }
      });

      if (mounted) {
        final savedItems = List<StockItem>.from(_items);
        // Show success and offer to print barcodes
        final shouldPrint = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('تم إدخال البضاعة بنجاح'),
            content: Text('تم إضافة ${savedItems.length} صنف\nالمخزن تم تحديثه تلقائيًا'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('إغلاق'),
              ),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(context, true),
                icon: const Icon(Icons.print),
                label: const Text('طباعة الباركودات'),
              ),
            ],
          ),
        );
        
        if (shouldPrint == true) {
          final List<BarcodeData> barcodes = [];
          for (final item in savedItems) {
            for (int i = 0; i < item.qty; i++) {
              barcodes.add(BarcodeData(
                code: item.code,
                name: item.name,
                price: item.price,
              ));
            }
          }
          await BarcodePrinter.printBarcodes(context, barcodes);
        }
        
        // Close the screen and return to inventory
        if (mounted) Navigator.pop(context, true);
      }
    } catch (e) {
      _showError('حدث خطأ: $e');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: Colors.green));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('إدخال بضاعة'),
        actions: [
          if (_items.isNotEmpty)
            TextButton.icon(
              onPressed: _submitStock,
              icon: const Icon(Icons.save, color: Colors.white),
              label: Text('حفظ (${_items.length})', style: const TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              inputFormatters: const [BarcodeInputFormatter()],
              decoration: InputDecoration(
                hintText: 'ابحث عن صنف موجود...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _searchItems('');
                        })
                    : null,
              ),
              onChanged: _searchItems,
            ),
          ),
          if (_searchController.text.isNotEmpty)
            Container(
              height: 200,
              color: Colors.grey[100],
              child: _isSearching
                  ? const Center(child: CircularProgressIndicator())
                  : _searchResults.isEmpty
                      ? const Center(child: Text('لا توجد نتائج'))
                      : ListView.builder(
                          itemCount: _searchResults.length,
                          itemBuilder: (context, index) {
                            final item = _searchResults[index];
                            return ListTile(
                              leading: const Icon(Icons.inventory_2),
                              title: Text(item.name),
                              subtitle: Text('${item.code} | ${item.price.toStringAsFixed(2)} ج.م | المخزون: ${item.stockQty}'),
                              onTap: () => _addExistingItem(item),
                            );
                          },
                        ),
            ),
          Expanded(
            child: _items.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_shopping_cart, size: 64, color: Colors.grey),
                        const SizedBox(height: 8),
                        const Text('لا توجد أصناف', style: TextStyle(color: Colors.grey)),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _addNewItem,
                          icon: const Icon(Icons.add),
                          label: const Text('إضافة صنف جديد'),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: item.isNew ? Colors.green : AppPalette.brand,
                            child: Icon(item.isNew ? Icons.fiber_new : Icons.update, color: Colors.white),
                          ),
                          title: Text(item.name),
                          subtitle: Text('${item.code} | ${item.price.toStringAsFixed(2)} ج.م'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () => _updateQty(index, item.qty - 1),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text('${item.qty}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () => _updateQty(index, item.qty + 1),
                              ),
                              PopupMenuButton(
                                itemBuilder: (context) => [
                                  const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit, size: 20), SizedBox(width: 8), Text('تعديل')])),
                                  const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete, size: 20, color: Colors.red), SizedBox(width: 8), Text('حذف', style: TextStyle(color: Colors.red))])),
                                ],
                                onSelected: (value) {
                                  if (value == 'edit') _showItemDialog(item: item);
                                  if (value == 'delete') _removeItem(index);
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: _items.isEmpty
          ? FloatingActionButton.extended(
              onPressed: _addNewItem,
              icon: const Icon(Icons.add),
              label: const Text('إضافة صنف جديد'),
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                FloatingActionButton.extended(
                  onPressed: _submitStock,
                  backgroundColor: Colors.green,
                  icon: const Icon(Icons.save),
                  label: Text('حفظ (${_items.length})'),
                  heroTag: 'save',
                ),
                const SizedBox(height: 10),
                FloatingActionButton(
                  onPressed: _addNewItem,
                  child: const Icon(Icons.add),
                  heroTag: 'add',
                ),
              ],
            ),
    );
  }
}

class StockItem {
  String code;
  String name;
  double price;
  int qty;
  bool isNew;
  int? existingId;

  StockItem({
    required this.code,
    required this.name,
    required this.price,
    required this.qty,
    required this.isNew,
    this.existingId,
  });
}

class BarcodeData {
  final String code;
  final String name;
  final double price;

  BarcodeData({required this.code, required this.name, required this.price});
}
