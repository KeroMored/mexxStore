import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart' as drift;
import 'package:win32/win32.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/thermal_printer.dart' as thermal;

class PosScreen extends StatefulWidget {
  final AppDatabase database;
  final User currentUser;

  const PosScreen({
    Key? key,
    required this.database,
    required this.currentUser,
  }) : super(key: key);

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _discountController = TextEditingController(text: '0');
  final FocusNode _searchFocusNode = FocusNode();
  
  final List<CartItem> _cart = [];
  List<Item> _searchResults = [];
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    // ✅ Focus على مربع البحث عند بناء الصفحة
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _discountController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  double get _subtotal => _cart.fold(0.0, (sum, item) => sum + (item.price * item.qty));
  double get _discount => double.tryParse(_discountController.text) ?? 0.0;
  double get _total => _subtotal - _discount;

  void _searchItems(String query) async {
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    
    // ✅ 1. Check for bundle barcode first
    final bundleMatch = await widget.database.getItemByBundleBarcode(query);
    if (bundleMatch != null && bundleMatch.bundleQty != null && bundleMatch.bundlePrice != null) {
      // Auto-add bundle to cart with bundle quantity and price
      _addBundleToCart(bundleMatch);
      _searchController.clear();
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }
    
    // ✅ 2. Check for exact code match (for barcode scanner)
    final exactMatch = await widget.database.getItemByCode(query);
    if (exactMatch != null) {
      // Auto-add to cart if exact barcode match
      _addToCart(exactMatch);
      _searchController.clear();
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }
    
    // ✅ 3. Otherwise do normal search (limit to 50 results for performance)
    final results = await widget.database.searchItems(query, limit: 50);
    setState(() {
      _searchResults = results;
      _isSearching = false;
    });
  }
  
  // ✅ Add bundle to cart (العرض الكامل)
  void _addBundleToCart(Item item) {
    final bundleQty = item.bundleQty!;
    final bundlePrice = item.bundlePrice!;
    final bundleUnitPrice = bundlePrice / bundleQty; // سعر القطعة في العرض
    
    setState(() {
      // Check if enough stock for bundle
      if (item.stockQty < bundleQty) {
        _showError('المخزون المتاح (${item.stockQty}) أقل من كمية العرض ($bundleQty)');
        return;
      }
      
      final existingIndex = _cart.indexWhere((ci) => ci.itemId == item.id);
      if (existingIndex != -1) {
        final currentItem = _cart[existingIndex];
        final newQty = currentItem.qty + bundleQty;
        if (newQty > item.stockQty) {
          _showError('الكمية المتاحة في المخزن: ${item.stockQty}');
          return;
        }
        
        // ✅ Replace with new CartItem if price is different (bundle vs individual)
        if ((currentItem.price - bundleUnitPrice).abs() > 0.01) {
          // Different prices - add as separate entry with bundle name
          _cart.add(CartItem(
            itemId: item.id,
            code: item.code,
            name: '${item.name} (عرض $bundleQty قطع)', // ✅ عرض العدد
            price: bundleUnitPrice,
            qty: bundleQty,
            availableStock: item.stockQty,
          ));
        } else {
          // Same price - just add quantity
          _cart[existingIndex] = CartItem(
            itemId: currentItem.itemId,
            code: currentItem.code,
            name: currentItem.name,
            price: currentItem.price,
            qty: newQty,
            availableStock: currentItem.availableStock,
          );
        }
      } else {
        // Add new cart item with bundle quantity and bundle unit price
        _cart.add(CartItem(
          itemId: item.id,
          code: item.code,
          name: '${item.name} (عرض $bundleQty قطع)', // ✅ عرض العدد
          price: bundleUnitPrice,
          qty: bundleQty,
          availableStock: item.stockQty,
        ));
      }
      _searchController.clear();
      _searchResults = [];
    });
    
    // ✅ Re-focus search box
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        _searchFocusNode.requestFocus();
      }
    });
  }

  void _addToCart(Item item) {
    setState(() {
      final existingIndex = _cart.indexWhere((ci) => ci.itemId == item.id);
      if (existingIndex != -1) {
        if (_cart[existingIndex].qty + 1 > item.stockQty) {
          _showError('الكمية المتاحة في المخزن: ${item.stockQty}');
          return;
        }
        _cart[existingIndex].qty++;
      } else {
        if (item.stockQty < 1) {
          _showError('الصنف غير متوفر في المخزن');
          return;
        }
        _cart.add(CartItem(
          itemId: item.id, code: item.code, name: item.name, price: item.price, qty: 1, availableStock: item.stockQty,
        ));
      }
      _searchController.clear();
      _searchResults = [];
    });
    // ✅ إعادة Focus لمربع البحث بعد إضافة منتج
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        _searchFocusNode.requestFocus();
      }
    });
  }

  // ✅ NEW: Dialog to enter quantity directly
  void _showQuantityDialog(int index) {
    final cartItem = _cart[index];
    final qtyController = TextEditingController(text: cartItem.qty.toString());
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تعديل الكمية'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              cartItem.name,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'المتاح في المخزن: ${cartItem.availableStock}',
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: qtyController,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'الكمية',
                border: OutlineInputBorder(),
                suffixText: 'قطعة',
              ),
              onSubmitted: (value) {
                final newQty = int.tryParse(value);
                if (newQty == null || newQty < 1) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('يجب إدخال عدد صحيح أكبر من صفر'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
                if (newQty > cartItem.availableStock) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('الكمية المتاحة في المخزن: ${cartItem.availableStock}'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
                Navigator.pop(context);
                _updateCartQty(index, newQty);
              },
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
              final newQty = int.tryParse(qtyController.text);
              if (newQty == null || newQty < 1) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('يجب إدخال عدد صحيح أكبر من صفر'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              if (newQty > cartItem.availableStock) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('الكمية المتاحة في المخزن: ${cartItem.availableStock}'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              Navigator.pop(context);
              _updateCartQty(index, newQty);
            },
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
  }
  
  void _updateCartQty(int index, int newQty) {
    if (newQty < 1) {
      _removeFromCart(index);
      return;
    }
    final cartItem = _cart[index];
    if (newQty > cartItem.availableStock) {
      _showError('الكمية المتاحة في المخزن: ${cartItem.availableStock}');
      return;
    }
    setState(() => _cart[index].qty = newQty);
  }

  void _removeFromCart(int index) => setState(() => _cart.removeAt(index));

  void _clearCart() {
    setState(() {
      _cart.clear();
      _discountController.text = '0';
    });
    // ✅ إعادة Focus لمربع البحث
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        _searchFocusNode.requestFocus();
      }
    });
  }

  // ✅ البيع مع طباعة مباشرة على الطابعة الحرارية
  Future<void> _completeSaleWithPrint() async {
    if (_cart.isEmpty) {
      _showError('السلة فارغة');
      return;
    }
    if (_total <= 0) {
      _showError('المبلغ الإجمالي يجب أن يكون أكبر من صفر');
      return;
    }
    try {
      final barcode = 'INV${DateTime.now().millisecondsSinceEpoch}';
      final saleId = await widget.database.insertSale(SalesCompanion.insert(
        date: DateTime.now(),
        subtotal: _subtotal,
        discount: drift.Value(_discount),
        total: _total,
        customerName: const drift.Value(null), // ✅ No customer name
        barcode: barcode,
        userId: drift.Value(widget.currentUser.id),
      ));
      
      final saleItemsList = <SaleItem>[];
      for (final cartItem in _cart) {
        await widget.database.insertSaleItem(SaleItemsCompanion.insert(
          saleId: saleId, itemId: cartItem.itemId, itemCode: cartItem.code, itemName: cartItem.name,
          qty: cartItem.qty, price: cartItem.price, lineTotal: cartItem.price * cartItem.qty,
        ));
        saleItemsList.add(SaleItem(
          id: 0, saleId: saleId, itemId: cartItem.itemId, itemCode: cartItem.code,
          itemName: cartItem.name, qty: cartItem.qty, price: cartItem.price,
          lineTotal: cartItem.price * cartItem.qty,
        ));
        final item = await widget.database.getItemById(cartItem.itemId);
        if (item != null) {
          await widget.database.updateItem(ItemsCompanion.insert(
            id: drift.Value(item.id), code: item.code, name: item.name, price: item.price,
            stockQty: drift.Value(item.stockQty - cartItem.qty), updatedAt: drift.Value(DateTime.now()),
          ));
        }
      }
      
      if (mounted) {
        final sale = Sale(
          id: saleId, date: DateTime.now(), subtotal: _subtotal, discount: _discount,
          total: _total, customerName: null, // ✅ No customer name
          barcode: barcode, userId: widget.currentUser.id, createdAt: DateTime.now(),
        );
        
        _clearCart();
        
        // ✅ طباعة مباشرة على الطابعة الحرارية
        await thermal.ThermalPrinter.printThermalInvoice(
          context,
          sale,
          saleItemsList,
          widget.database, // ✅ Pass database
        );
      }
    } catch (e) {
      _showError('حدث خطأ: $e');
    }
  }

  // ✅ البيع بدون طباعة
  Future<void> _completeSaleWithoutPrint() async {
    if (_cart.isEmpty) {
      _showError('السلة فارغة');
      return;
    }
    if (_total <= 0) {
      _showError('المبلغ الإجمالي يجب أن يكون أكبر من صفر');
      return;
    }
    try {
      final barcode = 'INV${DateTime.now().millisecondsSinceEpoch}';
      final saleId = await widget.database.insertSale(SalesCompanion.insert(
        date: DateTime.now(),
        subtotal: _subtotal,
        discount: drift.Value(_discount),
        total: _total,
        customerName: const drift.Value(null), // ✅ No customer name
        barcode: barcode,
        userId: drift.Value(widget.currentUser.id),
      ));
      
      for (final cartItem in _cart) {
        await widget.database.insertSaleItem(SaleItemsCompanion.insert(
          saleId: saleId, itemId: cartItem.itemId, itemCode: cartItem.code, itemName: cartItem.name,
          qty: cartItem.qty, price: cartItem.price, lineTotal: cartItem.price * cartItem.qty,
        ));
        final item = await widget.database.getItemById(cartItem.itemId);
        if (item != null) {
          await widget.database.updateItem(ItemsCompanion.insert(
            id: drift.Value(item.id), code: item.code, name: item.name, price: item.price,
            stockQty: drift.Value(item.stockQty - cartItem.qty), updatedAt: drift.Value(DateTime.now()),
          ));
        }
      }
      
      if (mounted) {
        _clearCart();
      }
    } catch (e) {
      _showError('حدث خطأ: $e');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

  // ✅ دالة جديدة لتعديل سعر المنتج في الفاتورة الحالية فقط
  Future<void> _editCartItemPrice(int index) async {
    final cartItem = _cart[index];
    final priceController = TextEditingController(text: cartItem.price.toStringAsFixed(2));

    final newPrice = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل سعر المنتج'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              cartItem.name,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'السعر الأصلي: ${cartItem.price.toStringAsFixed(2)} ج.م',
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: priceController,
              decoration: const InputDecoration(
                labelText: 'السعر الجديد',
                border: OutlineInputBorder(),
                suffixText: 'ج.م',
                prefixIcon: Icon(Icons.edit),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
              ],
              autofocus: true,
            ),
            const SizedBox(height: 8),
            Text(
              'ملاحظة: التعديل للفاتورة الحالية فقط',
              style: TextStyle(color: Colors.orange[700], fontSize: 12),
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
              final price = double.tryParse(priceController.text);
              if (price != null && price > 0) {
                Navigator.pop(ctx, price);
              } else {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('يرجى إدخال سعر صحيح'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );

    if (newPrice != null) {
      setState(() {
        _cart[index] = CartItem(
          itemId: cartItem.itemId,
          code: cartItem.code,
          name: cartItem.name,
          price: newPrice,
          qty: cartItem.qty,
          availableStock: cartItem.availableStock,
        );
      });
    }
  }

  // ✅ Helper function to switch keyboard to Arabic
  void _switchToArabicKeyboard() {
    try {
      // Get Arabic keyboard layout (0x0401 = Arabic (Saudi Arabia))
      // Using the correct format for keyboard layout identifier
      final arabicLayout = TEXT('00000401'); // Arabic keyboard layout ID
      final hkl = LoadKeyboardLayout(arabicLayout, KLF_ACTIVATE);
      if (hkl != 0) {
        ActivateKeyboardLayout(hkl, 0);
      }
      free(arabicLayout);
    } catch (e) {
      // Silently fail if keyboard switch is not available
      debugPrint('Failed to switch keyboard: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // ✅ تبديل اللغة للعربي عند بناء الصفحة
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _switchToArabicKeyboard();
    });
    
    return Scaffold(
          appBar: AppBar(
            title: const Text('نقطة البيع'),
            actions: [
              if (_cart.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.clear_all),
                  onPressed: _clearCart,
                  tooltip: 'مسح السلة',
                ),
            ],
          ),
          body: Row(
            children: [
              Expanded(
            flex: 2,
            child: Column(
              children: [
                // ✅ Search Box Only (at the top)
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    decoration: InputDecoration(
                      hintText: 'امسح الباركود أو ابحث عن صنف...', 
                      prefixIcon: const Icon(Icons.qr_code_scanner),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      suffixIcon: _searchController.text.isNotEmpty 
                        ? IconButton(
                            icon: const Icon(Icons.clear), 
                            onPressed: () { 
                              _searchController.clear(); 
                              _searchItems(''); 
                            }
                          ) 
                        : null,
                    ),
                    onChanged: _searchItems,
                    onSubmitted: (value) {
                      if (value.isNotEmpty) {
                        _searchItems(value);
                      }
                      // ✅ إعادة focus بعد الـ submit
                      Future.delayed(const Duration(milliseconds: 100), () {
                        if (mounted) {
                          _searchFocusNode.requestFocus();
                        }
                      });
                    },
                    onTap: _switchToArabicKeyboard,
                  ),
                ),
                
                // ✅ Search Results / Product List (expanded to fill space)
                Expanded(
                  child: _isSearching
                      ? const Center(child: CircularProgressIndicator())
                      : _searchResults.isEmpty && _searchController.text.isNotEmpty
                          ? const Center(child: Text('لا توجد نتائج'))
                          : ListView.builder(
                              itemCount: _searchResults.length,
                              itemBuilder: (context, index) {
                                final item = _searchResults[index];
                                return Card(
                                  margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  child: ListTile(
                                    leading: CircleAvatar(child: Text(item.name[0])),
                                    title: Text(item.name),
                                    subtitle: Text('الكود: ${item.code} | السعر: ${item.price.toStringAsFixed(2)} ج.م'),
                                    trailing: Text('المخزون: ${item.stockQty}', style: TextStyle(color: item.stockQty > 0 ? Colors.green : Colors.red, fontWeight: FontWeight.bold)),
                                    onTap: () => _addToCart(item),
                                  ),
                                );
                              },
                            ),
                ),
                
                // ✅ جزء الحساب منقول هنا (في الناحية اليسار)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withValues(alpha: 0.3),
                        spreadRadius: 1,
                        blurRadius: 5,
                        offset: const Offset(0, -2),
                      )
                    ],
                  ),
                  child: Column(
                    children: [
                      // Discount field
                      TextField(
                        controller: _discountController,
                        decoration: const InputDecoration(
                          labelText: 'الخصم',
                          border: OutlineInputBorder(),
                          isDense: true,
                          suffixText: 'ج.م',
                          prefixIcon: Icon(Icons.discount),
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                        onChanged: (_) => setState(() {}),
                        onEditingComplete: () {
                          // ✅ بعد ما تخلص من الخصم، ارجع للبحث
                          Future.delayed(const Duration(milliseconds: 100), () {
                            if (mounted) {
                              _searchFocusNode.requestFocus();
                            }
                          });
                        },
                      ),
                      
                      const SizedBox(height: 12),
                      
                      // Calculations
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('المجموع الفرعي:', style: TextStyle(fontSize: 14)),
                          Text('${_subtotal.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('الخصم:', style: TextStyle(fontSize: 14)),
                          Text('-${_discount.toStringAsFixed(2)} ج.م', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 14)),
                        ],
                      ),
                      const Divider(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('الإجمالي:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          Text('${_total.toStringAsFixed(2)} ج.م', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor)),
                        ],
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: ElevatedButton.icon(
                                onPressed: _cart.isEmpty ? null : () => _completeSaleWithPrint(),
                                icon: const Icon(Icons.print, size: 22),
                                label: const Text(
                                  'طباعة فاتورة',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: ElevatedButton.icon(
                                onPressed: _cart.isEmpty ? null : () => _completeSaleWithoutPrint(),
                                icon: const Icon(Icons.check_circle, size: 22),
                                label: const Text(
                                  'بدون فاتورة',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.orange,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 1,
            child: Container(
              decoration: BoxDecoration(color: Colors.grey[100], border: Border(left: BorderSide(color: Colors.grey[300]!))),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16), color: Theme.of(context).primaryColor,
                    child: Row(children: [const Icon(Icons.shopping_cart, color: Colors.white), const SizedBox(width: 8), Text('السلة (${_cart.length})', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold))]),
                  ),
                  Expanded(
                    child: _cart.isEmpty
                        ? const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.shopping_cart_outlined, size: 64, color: Colors.grey), SizedBox(height: 8), Text('السلة فارغة', style: TextStyle(color: Colors.grey))]))
                        : ListView.builder(
                            itemCount: _cart.length,
                            itemBuilder: (context, index) {
                              final cartItem = _cart[index];
                              return GestureDetector(
                                onDoubleTap: () => _editCartItemPrice(index),
                                child: Card(
                                  margin: const EdgeInsets.all(8),
                                  child: Padding(
                                    padding: const EdgeInsets.all(8.0),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(child: Text(cartItem.name, style: const TextStyle(fontWeight: FontWeight.bold))), IconButton(icon: const Icon(Icons.delete, color: Colors.red, size: 20), onPressed: () => _removeFromCart(index))]),
                                        Text('السعر: ${cartItem.price.toStringAsFixed(2)} ج.م', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Row(children: [
                                              IconButton(icon: const Icon(Icons.remove), onPressed: () => _updateCartQty(index, cartItem.qty - 1), style: IconButton.styleFrom(backgroundColor: Colors.grey[300], padding: EdgeInsets.zero, minimumSize: const Size(32, 32))),
                                              // ✅ Make quantity clickable
                                              InkWell(
                                                onTap: () => _showQuantityDialog(index),
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                                  decoration: BoxDecoration(
                                                    color: Colors.blue[50],
                                                    borderRadius: BorderRadius.circular(8),
                                                    border: Border.all(color: Colors.blue[200]!, width: 1),
                                                  ),
                                                  child: Text(
                                                    '${cartItem.qty}',
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                      fontWeight: FontWeight.bold,
                                                      color: Colors.blue[700],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              IconButton(icon: const Icon(Icons.add), onPressed: () => _updateCartQty(index, cartItem.qty + 1), style: IconButton.styleFrom(backgroundColor: Theme.of(context).primaryColor, foregroundColor: Colors.white, padding: EdgeInsets.zero, minimumSize: const Size(32, 32))),
                                            ]),
                                            Text('${(cartItem.price * cartItem.qty).toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CartItem {
  final int itemId;
  final String code;
  final String name;
  final double price;
  int qty;
  final int availableStock;
  CartItem({required this.itemId, required this.code, required this.name, required this.price, required this.qty, required this.availableStock});
}
