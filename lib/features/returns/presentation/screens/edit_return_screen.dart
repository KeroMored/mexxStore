import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart' as drift;
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';
import 'returns_archive_screen.dart';

class EditReturnScreen extends StatefulWidget {
  final AppDatabase database;
  final ReturnWithItems returnData;

  const EditReturnScreen({
    super.key,
    required this.database,
    required this.returnData,
  });

  @override
  State<EditReturnScreen> createState() => _EditReturnScreenState();
}

class _EditReturnScreenState extends State<EditReturnScreen> {
  late List<EditableReturnItem> _editableItems;
  bool _hasChanges = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    // Convert return items to editable items
    _editableItems = widget.returnData.items.map((item) {
      return EditableReturnItem(
        id: item.id,
        itemId: item.itemId,
        itemCode: item.itemCode,
        itemName: item.itemName,
        price: item.price,
        originalQty: item.qty,
        currentQty: item.qty,
        lineTotal: item.lineTotal,
      );
    }).toList();
  }

  double get _totalRefund {
    return _editableItems.fold(
      0.0,
      (sum, item) => sum + (item.price * item.currentQty),
    );
  }

  double get _originalTotal {
    return widget.returnData.returnRecord.refundAmount;
  }

  void _updateQuantity(int index, int newQty) {
    if (newQty < 0) return;

    setState(() {
      _editableItems[index].currentQty = newQty;
      _hasChanges = true;
    });
  }

  void _removeItem(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف المنتج'),
        content: Text('هل تريد حذف "${_editableItems[index].itemName}" من المرتجع؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _editableItems.removeAt(index);
                _hasChanges = true;
              });
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }

  Future<void> _searchAndAddItem() async {
    final searchController = TextEditingController();
    List<Item> searchResults = [];

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('إضافة منتج للمرتجع'),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: searchController,
                    decoration: const InputDecoration(
                      labelText: 'ابحث عن المنتج',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (query) async {
                      if (query.trim().isEmpty) {
                        setDialogState(() => searchResults = []);
                        return;
                      }

                      // Search by barcode first
                      final exactMatch = await widget.database.getItemByCode(query.trim());
                      if (exactMatch != null) {
                        setDialogState(() => searchResults = [exactMatch]);
                        return;
                      }

                      // Search by name
                      final results = await widget.database.searchItems(query.trim(), limit: 20);
                      setDialogState(() => searchResults = results);
                    },
                  ),
                  const SizedBox(height: 16),
                  if (searchResults.isNotEmpty)
                    SizedBox(
                      height: 300,
                      child: ListView.builder(
                        itemCount: searchResults.length,
                        itemBuilder: (context, index) {
                          final item = searchResults[index];
                          return ListTile(
                            title: Text(item.name),
                            subtitle: Text('${item.code} - ${item.price.toStringAsFixed(2)} ج.م'),
                            onTap: () {
                              Navigator.pop(context);
                              _showAddItemQuantityDialog(item);
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إلغاء'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showAddItemQuantityDialog(Item item) {
    final qtyController = TextEditingController(text: '1');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('السعر: ${item.price.toStringAsFixed(2)} ج.م'),
            const SizedBox(height: 16),
            TextField(
              controller: qtyController,
              decoration: const InputDecoration(
                labelText: 'الكمية',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4), // Max 9999
              ],
              autofocus: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              final qty = int.tryParse(qtyController.text) ?? 0;
              if (qty > 0) {
                setState(() {
                  // Check if item already exists
                  final existingIndex = _editableItems.indexWhere(
                    (e) => e.itemId == item.id,
                  );

                  if (existingIndex >= 0) {
                    // Add to existing quantity
                    _editableItems[existingIndex].currentQty += qty;
                  } else {
                    // Add new item
                    _editableItems.add(EditableReturnItem(
                      id: 0, // Will be created on save
                      itemId: item.id,
                      itemCode: item.code,
                      itemName: item.name,
                      price: item.price,
                      originalQty: 0,
                      currentQty: qty,
                      lineTotal: item.price * qty,
                    ));
                  }
                  _hasChanges = true;
                });
                Navigator.pop(context);
              }
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveChanges() async {
    if (!_hasChanges) {
      Navigator.pop(context);
      return;
    }

    if (_editableItems.isEmpty) {
      _showError('لا يمكن حفظ مرتجع بدون منتجات');
      return;
    }

    // Show confirmation
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد التعديل'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'سيتم تحديث المرتجع وإعادة حساب:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text('• المخزون'),
            const Text('• الإيرادات'),
            const Text('• الأرباح'),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('الإجمالي السابق:'),
                      Text(
                        '${_originalTotal.toStringAsFixed(2)} ج.م',
                        style: const TextStyle(
                          decoration: TextDecoration.lineThrough,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'الإجمالي الجديد:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${_totalRefund.toStringAsFixed(2)} ج.م',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.red,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('تأكيد التعديل'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isSaving = true);

    try {
      await _performReverseAndUpdate();
      
      if (mounted) {
        _showSuccess('تم تحديث المرتجع بنجاح');
        Navigator.pop(context, true); // Return true to indicate changes were made
      }
    } catch (e) {
      _showError('حدث خطأ: $e');
    } finally {
      setState(() => _isSaving = false);
    }
  }

  Future<void> _performReverseAndUpdate() async {
    final returnRecord = widget.returnData.returnRecord;
    final originalItems = widget.returnData.items;

    // ✅ STEP 1: REVERSE الفاتورة القديمة (عكس كل التأثيرات)
    for (var originalItem in originalItems) {
      // Reverse stock: المخزون كان زاد بالكمية القديمة، نرجعه زي ما كان
      final dbItem = await widget.database.getItemById(originalItem.itemId);
      if (dbItem != null) {
        await widget.database.updateItem(
          dbItem.toCompanion(true).copyWith(
            stockQty: drift.Value(dbItem.stockQty - originalItem.qty), // ✅ نطرح الكمية اللي كانت اترجعت
            updatedAt: drift.Value(DateTime.now()),
          ),
        );
      }
    }

    // ✅ STEP 2: حذف البيانات القديمة
    // Delete old sale items
    await widget.database.deleteSaleItemsBySaleId(returnRecord.originalSaleId);
    
    // Delete old return items
    await widget.database.deleteReturnItemsByReturnId(returnRecord.id);

    // ✅ STEP 3: تطبيق البيانات الجديدة
    final newRefundAmount = _totalRefund;

    // Update the sale record (negative sale)
    final sale = await widget.database.getSaleById(returnRecord.originalSaleId);
    if (sale != null) {
      await widget.database.updateSale(
        sale.toCompanion(true).copyWith(
          subtotal: drift.Value(-newRefundAmount),
          total: drift.Value(-newRefundAmount),
        ),
      );
    }

    // Update the return record
    await widget.database.updateReturn(
      returnRecord.toCompanion(true).copyWith(
        refundAmount: drift.Value(newRefundAmount),
      ),
    );

    // Insert new sale items and return items
    for (var item in _editableItems.where((i) => i.currentQty > 0)) {
      // Insert sale item (negative quantity)
      await widget.database.insertSaleItems([
        SaleItemsCompanion.insert(
          saleId: returnRecord.originalSaleId,
          itemId: item.itemId,
          itemCode: item.itemCode,
          itemName: item.itemName,
          qty: -item.currentQty, // Negative
          price: item.price,
          lineTotal: -(item.price * item.currentQty),
        ),
      ]);

      // Insert return item
      await widget.database.insertReturnItems([
        ReturnItemsCompanion.insert(
          returnId: returnRecord.id,
          itemId: item.itemId,
          itemCode: item.itemCode,
          itemName: item.itemName,
          qty: item.currentQty,
          price: item.price,
          lineTotal: item.price * item.currentQty,
        ),
      ]);

      // Update stock with NEW quantity
      final dbItem = await widget.database.getItemById(item.itemId);
      if (dbItem != null) {
        await widget.database.updateItem(
          dbItem.toCompanion(true).copyWith(
            stockQty: drift.Value(dbItem.stockQty + item.currentQty), // ✅ نضيف الكمية الجديدة
            updatedAt: drift.Value(DateTime.now()),
          ),
        );
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop && _hasChanges) {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('تحذير'),
              content: const Text('لديك تعديلات لم يتم حفظها. هل تريد المغادرة؟'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('البقاء'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  child: const Text('المغادرة'),
                ),
              ],
            ),
          );
          if (confirm == true && context.mounted) {
            Navigator.pop(context);
          }
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('تعديل مرتجع #${widget.returnData.returnRecord.id}'),
          backgroundColor: Colors.orange,
          foregroundColor: Colors.white,
          actions: [
            if (_hasChanges && !_isSaving)
              TextButton.icon(
                onPressed: _saveChanges,
                icon: const Icon(Icons.save, color: Colors.white),
                label: const Text(
                  'حفظ',
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
          ],
        ),
        body: _isSaving
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('جاري حفظ التعديلات...'),
                  ],
                ),
              )
            : Column(
                children: [
                  // Header with info
                  Container(
                    padding: const EdgeInsets.all(16),
                    color: Colors.orange[50],
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.calendar_today, size: 16, color: Colors.grey),
                            const SizedBox(width: 8),
                            Text(
                              DateFormat('yyyy-MM-dd HH:mm').format(
                                widget.returnData.returnRecord.date,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('الإجمالي السابق:'),
                                  Text(
                                    '${_originalTotal.toStringAsFixed(2)} ج.م',
                                    style: TextStyle(
                                      fontSize: 16,
                                      decoration: _hasChanges
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: _hasChanges ? Colors.grey : Colors.black,
                                    ),
                                  ),
                                ],
                              ),
                              if (_hasChanges) ...[
                                const Divider(),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'الإجمالي الجديد:',
                                      style: TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      '${_totalRefund.toStringAsFixed(2)} ج.م',
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.orange,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Items list
                  Expanded(
                    child: _editableItems.isEmpty
                        ? const Center(
                            child: Text('لا توجد منتجات في المرتجع'),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _editableItems.length,
                            itemBuilder: (context, index) {
                              final item = _editableItems[index];
                              final hasChanged = item.currentQty != item.originalQty;
                              
                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                color: hasChanged ? Colors.orange[50] : Colors.white,
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: hasChanged
                                        ? Colors.orange
                                        : Colors.grey[300],
                                    child: Icon(
                                      Icons.inventory_2,
                                      color: hasChanged ? Colors.white : Colors.grey,
                                    ),
                                  ),
                                  title: Text(
                                    item.itemName,
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('الكود: ${item.itemCode}'),
                                      Text(
                                        '${item.price.toStringAsFixed(2)} ج.م × ${item.currentQty} = ${(item.price * item.currentQty).toStringAsFixed(2)} ج.م',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.red,
                                        ),
                                      ),
                                      if (hasChanged)
                                        Text(
                                          'الكمية السابقة: ${item.originalQty}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[600],
                                            decoration: TextDecoration.lineThrough,
                                          ),
                                        ),
                                    ],
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.remove_circle, color: Colors.orange),
                                        onPressed: () => _updateQuantity(index, item.currentQty - 1),
                                      ),
                                      Text(
                                        '${item.currentQty}',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.add_circle, color: Colors.green),
                                        onPressed: () => _updateQuantity(index, item.currentQty + 1),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete, color: Colors.red),
                                        onPressed: () => _removeItem(index),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),

                  // Bottom bar
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 4,
                          offset: const Offset(0, -2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _searchAndAddItem,
                            icon: const Icon(Icons.add),
                            label: const Text('إضافة منتج'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                        if (_hasChanges) ...[
                          const SizedBox(width: 16),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _saveChanges,
                              icon: const Icon(Icons.save),
                              label: const Text('حفظ التعديلات'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// Model for editable return items
class EditableReturnItem {
  final int id; // Return item ID
  final int itemId;
  final String itemCode;
  final String itemName;
  final double price;
  final int originalQty;
  int currentQty;
  final double lineTotal;

  EditableReturnItem({
    required this.id,
    required this.itemId,
    required this.itemCode,
    required this.itemName,
    required this.price,
    required this.originalQty,
    required this.currentQty,
    required this.lineTotal,
  });
}
