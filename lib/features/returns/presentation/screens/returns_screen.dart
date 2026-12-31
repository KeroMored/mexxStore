import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart' as drift;
import 'package:win32/win32.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/design/app_components.dart';
import '../../../../core/design/app_tokens.dart';
import '../../../../core/utils/validation_helper.dart';
import 'returns_archive_screen.dart';

class ReturnsScreen extends StatefulWidget {
  final AppDatabase database;
  final User currentUser;

  const ReturnsScreen({
    super.key,
    required this.database,
    required this.currentUser,
  });

  @override
  State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final List<ReturnItem> _returnCart = [];
  List<Item> _searchResults = [];
  bool _isSearching = false;
  bool _isProcessing = false; // ✅ منع الضغط المتكرر

  @override
  void initState() {
    super.initState();
    _searchFocus.requestFocus();
    // ✅ تبديل اللغة للعربي عند فتح الصفحة
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _switchToArabicKeyboard();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  // ✅ Helper function to switch keyboard to Arabic
  void _switchToArabicKeyboard() {
    try {
      final arabicLayout = TEXT('00000401');
      final hkl = LoadKeyboardLayout(arabicLayout, KLF_ACTIVATE);
      if (hkl != 0) {
        ActivateKeyboardLayout(hkl, 0);
      }
      free(arabicLayout);
    } catch (e) {
      debugPrint('Failed to switch keyboard: $e');
    }
  }

  Future<void> _searchItem(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    setState(() => _isSearching = true);

    try {
      // ✅ Check for exact barcode match first (for scanner)
      final exactMatch = await widget.database.getItemByCode(query.trim());
      if (exactMatch != null) {
        // Auto-add to cart with quantity dialog
        setState(() {
          _isSearching = false;
          _searchResults = [];
        });
        _searchController.clear();
        _showQuantityDialog(exactMatch);
        return;
      }
      
      // ✅ Check bundle barcode too
      final bundleMatch = await widget.database.getItemByBundleBarcode(query.trim());
      if (bundleMatch != null) {
        // Auto-add to cart with quantity dialog
        setState(() {
          _isSearching = false;
          _searchResults = [];
        });
        _searchController.clear();
        _showQuantityDialog(bundleMatch);
        return;
      }

      // ✅ لو المدخل باركود فاتورة: نحمّل كل أصنافها مرة واحدة في قايمة المرتجع
      final invoice = await widget.database.getSaleByBarcode(query.trim());
      if (invoice != null && invoice.total > 0) {
        await _addInvoiceItemsToCart(invoice);
        return;
      }
      
      // ✅ Otherwise, search by name (for manual search)
      final results = await widget.database.searchItems(query.trim(), limit: 50);
      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
    } catch (e) {
      setState(() => _isSearching = false);
      _showError('خطأ في البحث: $e');
    }
  }

  void _addItemToCart(Item item) {
    _showQuantityDialog(item);
  }

  /// ✅ باركود فاتورة: نجيب أصناف الفاتورة كلها ونضيفها لقايمة المرتجع بسعر وكمية الفاتورة.
  /// المستخدم بعد كده يشيل السطور اللي مش عايزها ويدوس إرجاع زي العادي.
  Future<void> _addInvoiceItemsToCart(Sale invoice) async {
    try {
      final saleItems = await widget.database.getSaleItems(invoice.id);
      if (saleItems.isEmpty) {
        setState(() => _isSearching = false);
        _showError('الفاتورة #${invoice.id} مفيش فيها أصناف');
        return;
      }

      setState(() {
        for (final saleItem in saleItems) {
          final existingIndex = _returnCart.indexWhere(
            (r) => r.itemId == saleItem.itemId && r.bundleQty == 1,
          );

          if (existingIndex >= 0) {
            final newQty = _returnCart[existingIndex].qty + saleItem.qty;
            final actualQty = ValidationHelper.calculateActualQuantity(newQty, 1);
            if (actualQty == null) continue;
            _returnCart[existingIndex] = ReturnItem(
              itemId: saleItem.itemId,
              itemCode: saleItem.itemCode,
              itemName: saleItem.itemName,
              price: saleItem.price,
              qty: newQty,
              actualQty: actualQty,
              bundleQty: 1,
            );
          } else {
            _returnCart.add(ReturnItem(
              itemId: saleItem.itemId,
              itemCode: saleItem.itemCode,
              itemName: saleItem.itemName,
              price: saleItem.price,
              qty: saleItem.qty,
              actualQty: saleItem.qty,
              bundleQty: 1,
            ));
          }
        }
        _searchController.clear();
        _searchResults = [];
        _isSearching = false;
      });

      _showSuccess('تم تحميل ${saleItems.length} صنف من الفاتورة #${invoice.id}');
      _searchFocus.requestFocus();
    } catch (e) {
      setState(() => _isSearching = false);
      _showError('خطأ في تحميل الفاتورة: $e');
    }
  }

  void _showQuantityDialog(Item item) {
    final qtyController = TextEditingController(text: '1');
    final isBundle = item.bundleQty != null && item.bundleQty! > 1;
    final bundleQty = item.bundleQty ?? 1;
    
    // ✅ استخدام السعر الصحيح (سعر العرض أو سعر القطعة)
    final itemPrice = isBundle && item.bundlePrice != null 
        ? item.bundlePrice! 
        : item.price;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('الكود: ${item.code}'),
            Text('السعر: ${itemPrice.toStringAsFixed(2)} ج.م'),
            if (isBundle) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.local_offer, color: Colors.orange, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'عرض: $bundleQty قطع',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.orange,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: qtyController,
              decoration: InputDecoration(
                labelText: isBundle ? 'عدد العروض المرتجعة' : 'الكمية المرتجعة',
                border: const OutlineInputBorder(),
                suffixText: isBundle ? 'عرض' : 'قطعة',
                helperText: isBundle ? 'كل عرض = $bundleQty قطع' : null,
                errorText: qtyController.text.isNotEmpty && 
                           (int.tryParse(qtyController.text) ?? 0) > 9999
                    ? 'الحد الأقصى 9999'
                    : null,
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4), // ✅ حد أقصى 4 أرقام (9999)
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
              
              // ✅ Validate quantity
              final qtyError = ValidationHelper.validateInputQuantity(qty);
              if (qtyError != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(qtyError), backgroundColor: Colors.red),
                );
                return;
              }
              
              // ✅ Calculate actual quantity safely
              final actualQty = ValidationHelper.calculateActualQuantity(qty, bundleQty);
              if (actualQty == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(ValidationHelper.getOverflowErrorMessage('multiply')),
                    backgroundColor: Colors.red,
                    duration: const Duration(seconds: 4),
                  ),
                );
                return;
              }
              
              final displayName = isBundle ? '${item.name} (عرض $bundleQty قطع)' : item.name;
              
              setState(() {
                final existingIndex = _returnCart.indexWhere((r) => 
                  r.itemId == item.id && r.bundleQty == bundleQty);
                
                if (existingIndex >= 0) {
                  final newQty = _returnCart[existingIndex].qty + qty;
                  final newActualQty = ValidationHelper.calculateActualQuantity(newQty, bundleQty);
                  
                  if (newActualQty == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(ValidationHelper.getOverflowErrorMessage('add')),
                        backgroundColor: Colors.red,
                      ),
                    );
                    Navigator.pop(context);
                    return;
                  }
                  
                  _returnCart[existingIndex] = ReturnItem(
                    itemId: item.id,
                    itemCode: item.code,
                    itemName: displayName,
                    price: itemPrice, // ✅ استخدام السعر الصحيح
                    qty: newQty,
                    actualQty: newActualQty,
                    bundleQty: isBundle ? bundleQty : 1,
                  );
                } else {
                  _returnCart.add(ReturnItem(
                    itemId: item.id,
                    itemCode: item.code,
                    itemName: displayName,
                    price: itemPrice, // ✅ استخدام السعر الصحيح
                    qty: qty,
                    actualQty: actualQty,
                    bundleQty: isBundle ? bundleQty : 1,
                  ));
                }
                _searchController.clear();
                _searchResults = [];
                _searchFocus.requestFocus();
              });
              Navigator.pop(context);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  void _removeFromCart(int index) {
    setState(() => _returnCart.removeAt(index));
  }

  void _updateQuantity(int index, int newQty) {
    if (newQty <= 0) {
      _removeFromCart(index);
    } else {
      final item = _returnCart[index];
      
      // ✅ Validate quantity
      final qtyError = ValidationHelper.validateInputQuantity(newQty);
      if (qtyError != null) {
        _showError(qtyError);
        return;
      }
      
      // ✅ Calculate actual quantity safely
      final actualQty = ValidationHelper.calculateActualQuantity(newQty, item.bundleQty);
      if (actualQty == null) {
        _showError(ValidationHelper.getOverflowErrorMessage('multiply'));
        return;
      }
      
      setState(() {
        _returnCart[index] = ReturnItem(
          itemId: item.itemId,
          itemCode: item.itemCode,
          itemName: item.itemName,
          price: item.price,
          qty: newQty,
          actualQty: actualQty,
          bundleQty: item.bundleQty,
        );
      });
    }
  }

  double get _totalRefund {
    return _returnCart.fold(0.0, (sum, item) => sum + (item.price * item.qty));
  }

  Future<void> _processReturn() async {
    // ✅ منع الضغط المتكرر
    if (_isProcessing) {
      _showError('جاري معالجة الإرجاع...');
      return;
    }
    
    if (_returnCart.isEmpty) {
      _showError('لا توجد منتجات للإرجاع');
      return;
    }

    // Show confirmation dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppPalette.dangerTint,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.assignment_return, size: 17, color: AppPalette.danger),
            ),
            const SizedBox(width: AppSpace.sm),
            const Text('تأكيد الإرجاع', style: AppText.section),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 440),
          child: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('المنتجات المرتجعة', style: AppText.muted),
                const SizedBox(height: AppSpace.sm),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: _returnCart.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final item = _returnCart[index];
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppPalette.surfaceSoft,
                          borderRadius: AppRadius.smAll,
                          border: Border.all(color: AppPalette.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.itemName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.body,
                                  ),
                                  if (item.bundleQty > 1)
                                    Text('${item.actualQty} قطعة', style: AppText.muted),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpace.sm),
                            Text('${item.qty} ×', style: AppText.muted),
                            const SizedBox(width: AppSpace.sm),
                            SizedBox(
                              width: 96,
                              child: Text(
                                '${(item.price * item.qty).toStringAsFixed(2)} ج.م',
                                textAlign: TextAlign.end,
                                style: AppText.number,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                const Divider(height: 1),
                const SizedBox(height: AppSpace.md),
                Row(
                  children: [
                    const Text('إجمالي المبلغ المسترد', style: AppText.section),
                    const Spacer(),
                    Text(
                      '${_totalRefund.toStringAsFixed(2)} ج.م',
                      style: AppText.number.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppPalette.danger,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                const Text(
                  'سيتم إرجاع المنتجات للمخزن وخصم المبلغ من الإيرادات.',
                  style: AppText.muted,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد الإرجاع'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    // ✅ تفعيل حالة المعالجة
    setState(() => _isProcessing = true);

    try {
      // ✅ استخدام Transaction لمنع التداخل
      await widget.database.transaction(() async {
        // Generate unique barcode for return
        final returnBarcode = 'RET-${DateTime.now().millisecondsSinceEpoch}';
        
        // ✅ إنشاء Sale سالب لخصم المرتجع من الإيرادات
        final returnSaleId = await widget.database.insertSale(
          SalesCompanion.insert(
            date: DateTime.now(),
            subtotal: -_totalRefund, // قيمة سالبة مباشرة
            discount: const drift.Value(0.0),
            total: -_totalRefund, // قيمة سالبة مباشرة
            barcode: returnBarcode,
            userId: drift.Value(widget.currentUser.id),
            createdAt: drift.Value(DateTime.now()),
          ),
        );
        
        // Insert return record
        final returnId = await widget.database.insertReturn(
          ReturnsCompanion.insert(
            date: DateTime.now(),
            originalSaleId: returnSaleId, // Link to the negative sale
            invoiceBarcode: returnBarcode,
            refundAmount: _totalRefund,
            userId: drift.Value(widget.currentUser.id),
          ),
        );

        // Insert return items and update inventory
        for (var item in _returnCart) {
          // ✅ استخدام actualQty للكمية الفعلية المرتجعة
          await widget.database.insertSaleItems([
            SaleItemsCompanion.insert(
              saleId: returnSaleId,
              itemId: item.itemId,
              itemCode: item.itemCode,
              itemName: item.itemName,
              qty: -item.actualQty, // ✅ كمية سالبة (الكمية الفعلية)
              price: item.price,
              lineTotal: -(item.price * item.qty), // قيمة سالبة
            ),
          ]);
          
          await widget.database.insertReturnItems([
            ReturnItemsCompanion.insert(
              returnId: returnId,
              itemId: item.itemId,
              itemCode: item.itemCode,
              itemName: item.itemName,
              qty: item.actualQty, // ✅ الكمية الفعلية المرتجعة
              price: item.price,
              lineTotal: item.price * item.qty,
            ),
          ]);

          // ✅ Update stock - قراءة وتحديث ذرية (atomic)
          final dbItem = await widget.database.getItemById(item.itemId);
          if (dbItem == null) {
            throw Exception('المنتج "${item.itemName}" غير موجود في المخزون!');
          }
          
          // ✅ Safe addition with overflow check
          final newStock = ValidationHelper.safeAdd(dbItem.stockQty, item.actualQty);
          if (newStock == null) {
            throw Exception('⚠️ خطأ: لا يمكن إضافة ${item.actualQty} إلى مخزون "${item.itemName}"\nالعملية ستسبب تجاوز الحد المسموح!\n\nالعملية ملغية لحماية بياناتك.');
          }
          
          // ✅ CRITICAL: Validate before database write
          final dbWriteError = ValidationHelper.validateBeforeDbWrite(newStock, item.bundleQty);
          if (dbWriteError != null) {
            throw Exception('🚫 تم منع الكتابة في قاعدة البيانات:\n$dbWriteError\n\nالمخزون الحالي: ${dbItem.stockQty}\nمحاولة الإضافة: ${item.actualQty}\nالنتيجة المرفوضة: $newStock');
          }
          
          // ✅ Debug log قبل التحديث
          debugPrint('🔄 تحديث مخزون: ${item.itemName}');
          debugPrint('   القديم: ${dbItem.stockQty}');
          debugPrint('   الإضافة: ${item.actualQty}');
          debugPrint('   الجديد: $newStock');
          debugPrint('   ✅ Validation passed - safe to write');
          
          await widget.database.updateItem(
            dbItem.toCompanion(true).copyWith(
              stockQty: drift.Value(newStock), // ✅ إضافة آمنة ومفحوصة
              updatedAt: drift.Value(DateTime.now()),
            ),
          );
          
          // ✅ Verify update - قراءة مرة أخرى للتأكد
          final verifyItem = await widget.database.getItemById(item.itemId);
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
      });

      _showSuccess('تم الإرجاع بنجاح\nالمبلغ المسترد: ${_totalRefund.toStringAsFixed(2)} ج.م');
      
      setState(() {
        _returnCart.clear();
        _searchController.clear();
        _searchResults = [];
        _isProcessing = false; // ✅ إيقاف حالة المعالجة
      });
      _searchFocus.requestFocus();
    } catch (e) {
      setState(() => _isProcessing = false); // ✅ إيقاف حالة المعالجة عند الخطأ
      _showError('حدث خطأ: $e');
      debugPrint('❌ خطأ في المرتجع: $e');
    }
  }

  void _clearCart() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('مسح السلة'),
        content: const Text('هل تريد مسح جميع المنتجات من سلة الإرجاع؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _returnCart.clear();
                _searchController.clear();
                _searchResults = [];
              });
              Navigator.pop(context);
              _searchFocus.requestFocus();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('مسح الكل'),
          ),
        ],
      ),
    );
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
    return Scaffold(
      appBar: AppBar(
        title: const AppPageTitle(
          title: 'المرتجعات',
          subtitle: 'ابحث عن صنف لإرجاعه من الفاتورة',
        ),
        actions: [
          // ✅ زر سجل المرتجعات
          AppBarAction(
            icon: Icons.history,
            label: 'سجل المرتجعات',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ReturnsArchiveScreen(
                    database: widget.database,
                  ),
                ),
              );
            },
          ),
          if (_returnCart.isNotEmpty)
            AppBarAction(
              icon: Icons.delete_sweep,
              label: 'مسح الكل',
              onPressed: _clearCart,
            ),
          const SizedBox(width: AppSpace.xl),
        ],
      ),
      body: Row(
        children: [
          // Left Side: Cart Summary (like POS but on the left)
          Expanded(
            flex: 2,
            child: Container(
              margin: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, 0, AppSpace.lg),
              decoration: BoxDecoration(
                color: AppPalette.surface,
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: AppPalette.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  // Summary Header
                  Container(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    decoration: const BoxDecoration(
                      color: AppPalette.surfaceSoft,
                      border: Border(bottom: BorderSide(color: AppPalette.border)),
                    ),
                    child: Column(
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.assignment_return, color: Colors.red),
                            SizedBox(width: 8),
                            Text(
                              'سلة الإرجاع',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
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
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Flexible(
                                child: Text(
                                  'المبلغ المسترد:',
                                  style: TextStyle(fontSize: 15),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: Text(
                                    '${_totalRefund.toStringAsFixed(2)} ج.م',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.red,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Cart Items List
                  Expanded(
                    child: _returnCart.isEmpty
                        ? const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.shopping_basket_outlined, size: 64, color: Colors.grey),
                                SizedBox(height: 16),
                                Text(
                                  'ابحث عن منتج لإرجاعه',
                                  style: TextStyle(color: Colors.grey, fontSize: 16),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(8),
                            itemCount: _returnCart.length,
                            itemBuilder: (context, index) {
                              final item = _returnCart[index];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: Colors.red[100],
                                    child: const Icon(Icons.inventory_2, color: Colors.red),
                                  ),
                                  title: Text(
                                    item.itemName,
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  subtitle: Text(
                                    item.bundleQty > 1
                                        ? '${item.price.toStringAsFixed(2)} ج.م × ${item.qty} عرض = ${(item.price * item.qty).toStringAsFixed(2)} ج.م (${item.actualQty} قطعة)'
                                        : '${item.price.toStringAsFixed(2)} ج.م × ${item.qty} = ${(item.price * item.qty).toStringAsFixed(2)} ج.م',
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.remove_circle, color: Colors.orange),
                                        onPressed: () => _updateQuantity(index, item.qty - 1),
                                      ),
                                      Text(
                                        '${item.qty}',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.add_circle, color: Colors.green),
                                        onPressed: () => _updateQuantity(index, item.qty + 1),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete, color: Colors.red),
                                        onPressed: () => _removeFromCart(index),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),

                  // Return Button
                  if (_returnCart.isNotEmpty)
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
                      child: SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton.icon(
                          onPressed: _isProcessing ? null : _processReturn, // ✅ تعطيل الزر أثناء المعالجة
                          icon: _isProcessing 
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                )
                              : const Icon(Icons.assignment_return, size: 28),
                          label: Text(
                            _isProcessing ? 'جاري المعالجة...' : 'إتمام الإرجاع',
                            style: const TextStyle(fontSize: 20),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Right Side: Search and Products
          Expanded(
            flex: 3,
            child: Column(
              children: [
                // Search Box
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.md),
                  child: AppSearchField(
                    controller: _searchController,
                    focusNode: _searchFocus,
                    hint: 'ابحث بالاسم أو الكود أو امسح الباركود...',
                    onChanged: _searchItem,
                    onSubmitted: _searchItem,
                    trailing: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 20),
                            onPressed: () {
                              _searchController.clear();
                              _searchResults = [];
                              setState(() {});
                            },
                          )
                        : null,
                  ),
                ),

                // Search Results
                Expanded(
                  child: _isSearching
                      ? const Center(child: CircularProgressIndicator())
                      : _searchResults.isEmpty && _searchController.text.isEmpty
                          ? const Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.search, size: 64, color: Colors.grey),
                                  SizedBox(height: 16),
                                  Text(
                                    'ابدأ البحث عن منتج',
                                    style: TextStyle(color: Colors.grey, fontSize: 16),
                                  ),
                                ],
                              ),
                            )
                          : _searchResults.isEmpty
                              ? const Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey),
                                      SizedBox(height: 16),
                                      Text(
                                        'لا توجد نتائج',
                                        style: TextStyle(color: Colors.grey, fontSize: 16),
                                      ),
                                    ],
                                  ),
                                )
                              : GridView.builder(
                                  padding: const EdgeInsets.all(16),
                                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    childAspectRatio: 1.2,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                  ),
                                  itemCount: _searchResults.length,
                                  itemBuilder: (context, index) {
                                    final item = _searchResults[index];
                                    return Card(
                                      elevation: 2,
                                      child: InkWell(
                                        onTap: () => _addItemToCart(item),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.name,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'الكود: ${item.code}',
                                                style: TextStyle(
                                                  color: Colors.grey[600],
                                                  fontSize: 12,
                                                ),
                                              ),
                                              const Spacer(),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text(
                                                    '${item.price.toStringAsFixed(2)} ج.م',
                                                    style: const TextStyle(
                                                      color: Colors.red,
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: AppPalette.brandTint,
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                    child: Text(
                                                      '${item.stockQty}',
                                                      style: TextStyle(
                                                        color: AppPalette.brandDeep,
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ),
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
        ],
      ),
    );
  }
}

class ReturnItem {
  final int itemId;
  final String itemCode;
  final String itemName;
  final double price;
  final int qty; // عدد العروض/القطع المرتجعة
  final int actualQty; // الكمية الفعلية للمخزون (qty × bundleQty)
  final int bundleQty; // عدد القطع في العرض (1 للمنتجات العادية)

  ReturnItem({
    required this.itemId,
    required this.itemCode,
    required this.itemName,
    required this.price,
    required this.qty,
    required this.actualQty,
    required this.bundleQty,
  });
}
