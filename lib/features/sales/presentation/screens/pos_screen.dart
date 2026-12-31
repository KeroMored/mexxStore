import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart' as drift;
import 'package:win32/win32.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/design/app_components.dart';
import '../../../../core/design/app_tokens.dart';
import '../../../../core/utils/thermal_printer.dart' as thermal;

class PosScreen extends StatefulWidget {
  final AppDatabase database;
  final User currentUser;

  /// ✅ هل نقطة البيع هي الشاشة الظاهرة دلوقتي؟ (الشاشات في IndexedStack فبتفضل عايشة)
  final bool isActive;

  const PosScreen({
    Key? key,
    required this.database,
    required this.currentUser,
    this.isActive = true,
  }) : super(key: key);

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _discountController = TextEditingController(text: '0');
  final FocusNode _searchFocusNode = FocusNode();

  /// ✅ مؤقت إرجاع الفوكس لمربع الاسكان بعد ما يسيبه المستخدم
  Timer? _focusRestoreTimer;
  
  final List<CartItem> _cart = [];
  List<Item> _searchResults = [];
  bool _isSearching = false;
  bool _isProcessingSale = false; // ✅ منع الحفظ المكرر أثناء الحفظ/الطباعة

  @override
  void initState() {
    super.initState();
    // ✅ الفوكس يفضل على مربع الاسكان طول ما احنا في الشاشة
    FocusManager.instance.addListener(_handleGlobalFocusChange);
    // ✅ Focus على مربع البحث عند بناء الصفحة
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchFocusNode.requestFocus();
    });
  }

  @override
  void didUpdateWidget(PosScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // ✅ رجعنا لنقطة البيع من شاشة تانية: الفوكس يرجع على مربع الاسكان فورًا
    if (!oldWidget.isActive && widget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // ما بنسرقش الفوكس لو في دايلوج/شاشة مفتوحة فوقنا
        if (ModalRoute.of(context)?.isCurrent != true) return;
        _searchFocusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    // ✅ وقف إرجاع الفوكس بمجرد الخروج من الشاشة (مافيش loop بعد الخروج)
    FocusManager.instance.removeListener(_handleGlobalFocusChange);
    _focusRestoreTimer?.cancel();
    _searchController.dispose();
    _discountController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// ✅ لو الفوكس خرج من مربع الاسكان (دوسة على حاجة تانية، إضافة صنف، أي حاجة)
  /// نرجّعه بعد لحظة قصيرة. ما بنسحبش الفوكس من حقل تاني المستخدم بيكتب فيه،
  /// وما بنعملش حاجة لو في دايلوج مفتوح فوق الشاشة.
  void _handleGlobalFocusChange() {
    _focusRestoreTimer?.cancel();
    if (!mounted) return;
    // ✅ الشاشة مش ظاهرة؟ ما نرجّعش الفوكس لنفسنا
    if (!widget.isActive) return;
    if (_searchFocusNode.hasFocus) return;
    if (_isTypingInAnotherField) return;

    _focusRestoreTimer = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      if (_searchFocusNode.hasFocus) return;
      if (_isTypingInAnotherField) return;
      // في دايلوج/شاشة مفتوحة فوقنا؟ سيبها في حالها
      if (ModalRoute.of(context)?.isCurrent != true) return;
      _searchFocusNode.requestFocus();
    });
  }

  /// ✅ هل المستخدم واقف في حقل كتابة تاني (زي الخصم أو حقل جوه دايلوج)؟
  bool get _isTypingInAnotherField {
    final focusedContext = FocusManager.instance.primaryFocus?.context;
    if (focusedContext == null) return false;
    return focusedContext.findAncestorStateOfType<EditableTextState>() != null;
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

  // ✅ حفظ الفاتورة كوحدة واحدة داخل Transaction:
  // الفاتورة + أصنافها + خصم المخزون. لو فشل أي جزء لا يُحفظ أي شيء.
  Future<({Sale sale, List<SaleItem> items})> _saveSale() async {
    final saleDate = DateTime.now();
    final barcode = 'INV${saleDate.millisecondsSinceEpoch}';
    final subtotal = _subtotal;
    final discount = _discount;
    final total = _total;

    // نسخة ثابتة من السلة حتى لا تتغير أثناء الحفظ
    final cartSnapshot = _cart
        .map((c) => CartItem(
              itemId: c.itemId,
              code: c.code,
              name: c.name,
              price: c.price,
              qty: c.qty,
              availableStock: c.availableStock,
            ))
        .toList();

    return widget.database.transaction(() async {
      final saleId = await widget.database.insertSale(SalesCompanion.insert(
        date: saleDate,
        subtotal: subtotal,
        discount: drift.Value(discount),
        total: total,
        customerName: const drift.Value(null), // ✅ No customer name
        barcode: barcode,
        userId: drift.Value(widget.currentUser.id),
      ));

      final saleItemsList = <SaleItem>[];
      for (final cartItem in cartSnapshot) {
        await widget.database.insertSaleItem(SaleItemsCompanion.insert(
          saleId: saleId,
          itemId: cartItem.itemId,
          itemCode: cartItem.code,
          itemName: cartItem.name,
          qty: cartItem.qty,
          price: cartItem.price,
          lineTotal: cartItem.price * cartItem.qty,
        ));
        saleItemsList.add(SaleItem(
          id: 0,
          saleId: saleId,
          itemId: cartItem.itemId,
          itemCode: cartItem.code,
          itemName: cartItem.name,
          qty: cartItem.qty,
          price: cartItem.price,
          lineTotal: cartItem.price * cartItem.qty,
        ));
        // ✅ خصم المخزون بأمان: يقرأ صف الصنف كامل ويكتب الكمية فقط
        await widget.database.adjustStockQty(cartItem.itemId, -cartItem.qty);
      }

      final sale = Sale(
        id: saleId,
        date: saleDate,
        subtotal: subtotal,
        discount: discount,
        total: total,
        customerName: null, // ✅ No customer name
        barcode: barcode,
        userId: widget.currentUser.id,
        createdAt: saleDate,
      );

      return (sale: sale, items: saleItemsList);
    });
  }

  // ✅ البيع مع طباعة مباشرة على الطابعة الحرارية
  Future<void> _completeSaleWithPrint() async {
    if (_isProcessingSale) return;
    if (_cart.isEmpty) {
      _showError('السلة فارغة');
      return;
    }
    if (_total <= 0) {
      _showError('المبلغ الإجمالي يجب أن يكون أكبر من صفر');
      return;
    }

    setState(() => _isProcessingSale = true);
    try {
      final result = await _saveSale();
      if (!mounted) return;
      _clearCart();

      // ✅ طباعة مباشرة على الطابعة الحرارية
      await thermal.ThermalPrinter.printThermalInvoice(
        context,
        result.sale,
        result.items,
        widget.database, // ✅ Pass database
      );
    } catch (e) {
      _showError('حدث خطأ: $e');
    } finally {
      if (mounted) setState(() => _isProcessingSale = false);
    }
  }

  // ✅ البيع بدون طباعة
  Future<void> _completeSaleWithoutPrint() async {
    if (_isProcessingSale) return;
    if (_cart.isEmpty) {
      _showError('السلة فارغة');
      return;
    }
    if (_total <= 0) {
      _showError('المبلغ الإجمالي يجب أن يكون أكبر من صفر');
      return;
    }

    setState(() => _isProcessingSale = true);
    try {
      await _saveSale();
      if (!mounted) return;
      _clearCart();
    } catch (e) {
      _showError('حدث خطأ: $e');
    } finally {
      if (mounted) setState(() => _isProcessingSale = false);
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
        title: const AppPageTitle(
          title: 'نقطة البيع',
          subtitle: 'امسح الباركود أو ابحث بالاسم لإضافة صنف',
        ),
        actions: [
          if (_cart.isNotEmpty)
            AppBarAction(
              icon: Icons.clear_all,
              label: 'مسح السلة',
              onPressed: _clearCart,
            ),
          const SizedBox(width: AppSpace.xl),
        ],
      ),
      body: Row(
        children: [
          // ==================== الأصناف والحساب ====================
          Expanded(
            flex: 2,
            child: Column(
              children: [
                // ✅ Search Box Only (at the top)
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.md),
                  child: AppSearchField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    hint: 'امسح الباركود أو ابحث عن صنف...',
                    icon: Icons.qr_code_scanner,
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
                    trailing: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 20),
                            onPressed: () {
                              _searchController.clear();
                              _searchItems('');
                            },
                          )
                        : null,
                  ),
                ),

                // ✅ Search Results / Product List (expanded to fill space)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.md),
                    decoration: BoxDecoration(
                      color: AppPalette.surface,
                      borderRadius: AppRadius.mdAll,
                      border: Border.all(color: AppPalette.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _isSearching
                        ? const Center(child: CircularProgressIndicator())
                        : _searchResults.isEmpty && _searchController.text.isNotEmpty
                            ? const AppEmptyState(
                                icon: Icons.search_off,
                                title: 'لا توجد نتائج',
                                subtitle: 'تأكد من الكود أو الاسم وجرب مرة أخرى.',
                              )
                            : _searchResults.isEmpty
                                ? const AppEmptyState(
                                    icon: Icons.qr_code_scanner,
                                    title: 'ابدأ بمسح الباركود',
                                    subtitle: 'أو اكتب اسم الصنف في شريط البحث بالأعلى.',
                                  )
                                : ListView.separated(
                                    padding: EdgeInsets.zero,
                                    itemCount: _searchResults.length,
                                    separatorBuilder: (_, __) => const Divider(height: 1, color: AppPalette.border),
                                    itemBuilder: (context, index) {
                                      final item = _searchResults[index];
                                      final outOfStock = item.stockQty <= 0;
                                      return Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          hoverColor: AppPalette.hover,
                                          onTap: () => _addToCart(item),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 30,
                                                  height: 30,
                                                  alignment: Alignment.center,
                                                  decoration: BoxDecoration(
                                                    color: AppPalette.brandTint,
                                                    borderRadius: BorderRadius.circular(8),
                                                  ),
                                                  child: Text(
                                                    item.name.trim().isEmpty ? '؟' : item.name.trim().characters.first,
                                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppPalette.brandDeep),
                                                  ),
                                                ),
                                                const SizedBox(width: AppSpace.md),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        item.name,
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppPalette.ink),
                                                      ),
                                                      Text(
                                                        'الكود: ${item.code}',
                                                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppPalette.muted),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 110,
                                                  child: Text(
                                                    '${item.price.toStringAsFixed(2)} ج.م',
                                                    style: AppText.number,
                                                  ),
                                                ),
                                                AppBadge(
                                                  label: '${item.stockQty}',
                                                  icon: Icons.inventory_2_outlined,
                                                  tone: outOfStock
                                                      ? AppBadgeTone.danger
                                                      : item.stockQty <= 10
                                                          ? AppBadgeTone.warning
                                                          : AppBadgeTone.success,
                                                ),
                                                const SizedBox(width: AppSpace.md),
                                                const Icon(Icons.add_circle, size: 20, color: AppPalette.brand),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                  ),
                ),

                // ✅ جزء الحساب (أسفل قائمة الأصناف)
                Container(
                  margin: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.lg),
                  padding: const EdgeInsets.all(AppSpace.lg),
                  decoration: BoxDecoration(
                    color: AppPalette.surface,
                    borderRadius: AppRadius.mdAll,
                    border: Border.all(color: AppPalette.border),
                  ),
                  child: Column(
                    children: [
                      // Discount field
                      TextField(
                        controller: _discountController,
                        decoration: const InputDecoration(
                          labelText: 'الخصم',
                          suffixText: 'ج.م',
                          prefixIcon: Icon(Icons.discount_outlined, size: 20),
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

                      const SizedBox(height: AppSpace.md),

                      // Calculations
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('المجموع الفرعي', style: AppText.muted),
                          Text('${_subtotal.toStringAsFixed(2)} ج.م', style: AppText.number),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('الخصم', style: AppText.muted),
                          Text(
                            '-${_discount.toStringAsFixed(2)} ج.م',
                            style: AppText.number.copyWith(color: AppPalette.danger),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSpace.sm),
                        child: Divider(height: 1),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'الإجمالي',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppPalette.ink),
                          ),
                          Text(
                            '${_total.toStringAsFixed(2)} ج.م',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppPalette.brandDeep,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: AppSpace.lg),

                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: ElevatedButton.icon(
                                onPressed: _cart.isEmpty || _isProcessingSale ? null : () => _completeSaleWithPrint(),
                                icon: const Icon(Icons.print, size: 20),
                                label: const Text('طباعة فاتورة', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppPalette.success,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: _cart.isEmpty || _isProcessingSale ? null : () => _completeSaleWithoutPrint(),
                                icon: const Icon(Icons.check_circle_outline, size: 20),
                                label: const Text('بدون فاتورة', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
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

          // ==================== السلة ====================
          Expanded(
            flex: 1,
            child: Container(
              margin: const EdgeInsets.only(top: AppSpace.lg, bottom: AppSpace.lg, left: AppSpace.lg),
              decoration: BoxDecoration(
                color: AppPalette.surface,
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: AppPalette.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
                    decoration: const BoxDecoration(
                      color: AppPalette.surfaceSoft,
                      border: Border(bottom: BorderSide(color: AppPalette.border)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.shopping_cart_outlined, size: 18, color: AppPalette.inkSoft),
                        const SizedBox(width: AppSpace.sm),
                        const Text(
                          'السلة',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppPalette.ink),
                        ),
                        const Spacer(),
                        AppBadge(label: '${_cart.length}', tone: AppBadgeTone.brand),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _cart.isEmpty
                        ? const AppEmptyState(
                            icon: Icons.shopping_cart_outlined,
                            title: 'السلة فارغة',
                            subtitle: 'أضف صنفاً من القائمة ليبدأ الحساب.',
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(AppSpace.sm),
                            itemCount: _cart.length,
                            itemBuilder: (context, index) {
                              final cartItem = _cart[index];
                              return GestureDetector(
                                onDoubleTap: () => _editCartItemPrice(index),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: AppSpace.sm),
                                  padding: const EdgeInsets.all(AppSpace.md),
                                  decoration: BoxDecoration(
                                    color: AppPalette.surface,
                                    borderRadius: AppRadius.smAll,
                                    border: Border.all(color: AppPalette.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              cartItem.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppPalette.ink),
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline, color: AppPalette.danger, size: 18),
                                            visualDensity: VisualDensity.compact,
                                            onPressed: () => _removeFromCart(index),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        'السعر: ${cartItem.price.toStringAsFixed(2)} ج.م',
                                        style: AppText.muted,
                                      ),
                                      const SizedBox(height: AppSpace.sm),
                                      Row(
                                        children: [
                                          _qtyButton(
                                            icon: Icons.remove,
                                            onTap: () => _updateCartQty(index, cartItem.qty - 1),
                                            filled: false,
                                          ),
                                          InkWell(
                                            onTap: () => _showQuantityDialog(index),
                                            borderRadius: AppRadius.smAll,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: AppPalette.brandTint,
                                                borderRadius: AppRadius.smAll,
                                              ),
                                              child: Text(
                                                '${cartItem.qty}',
                                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppPalette.brandDeep),
                                              ),
                                            ),
                                          ),
                                          _qtyButton(
                                            icon: Icons.add,
                                            onTap: () => _updateCartQty(index, cartItem.qty + 1),
                                            filled: true,
                                          ),
                                          const Spacer(),
                                          Text(
                                            '${(cartItem.price * cartItem.qty).toStringAsFixed(2)} ج.م',
                                            style: AppText.number.copyWith(fontSize: 14.5),
                                          ),
                                        ],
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
            ),
          ),
        ],
      ),
    );
  }

  /// ✅ زر صغير للكمية داخل السلة
  Widget _qtyButton({required IconData icon, required VoidCallback onTap, required bool filled}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
      child: Material(
        color: filled ? AppPalette.brand : AppPalette.surfaceSoft,
        borderRadius: AppRadius.smAll,
        child: InkWell(
          borderRadius: AppRadius.smAll,
          onTap: onTap,
          child: SizedBox(
            width: 30,
            height: 30,
            child: Icon(icon, size: 16, color: filled ? Colors.white : AppPalette.inkSoft),
          ),
        ),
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
