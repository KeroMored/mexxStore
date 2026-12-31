import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart' as drift;
import 'package:win32/win32.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/design/app_components.dart';
import '../../../../core/design/app_tokens.dart';
import '../../../../core/utils/dialog_utils.dart';
import '../../../../core/services/cost_visibility.dart';
import '../../../../core/utils/label_printer.dart';
import 'new_purchase_order_screen.dart';
import 'purchase_orders_screen.dart';

class InventoryScreen extends StatefulWidget {
  final AppDatabase database;
  final User currentUser;

  const InventoryScreen({Key? key, required this.database, required this.currentUser}) : super(key: key);

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<Item> _items = [];
  bool _isLoading = false;
  bool _hasMoreData = true;
  int _currentPage = 0;
  final int _pageSize = 50;
  Stream<List<Item>>? _itemsStream;
  
  // ✅ Sort settings
  String _sortBy = 'name'; // 'name', 'price', 'stockQty'
  bool _sortAscending = true;

  @override
  void initState() {
    super.initState();
    _itemsStream = widget.database.watchAllItems();
    _loadItems();
    _scrollController.addListener(_onScroll);
    
    // ✅ Listen to database changes and refresh
    _itemsStream!.listen((_) {
      if (mounted && !_isLoading) {
        _loadItems(refresh: true);
      }
    });
    
    // ✅ تبديل اللغة للعربي عند فتح الصفحة
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _switchToArabicKeyboard();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent * 0.8) {
      if (!_isLoading && _hasMoreData) {
        _loadMoreItems();
      }
    }
  }

  Future<void> _loadItems({bool refresh = false}) async {
    if (_isLoading) return;
    
    setState(() {
      _isLoading = true;
      if (refresh) {
        _items = [];
        _currentPage = 0;
        _hasMoreData = true;
      }
    });

    try {
      final searchQuery = _searchController.text.trim();
      final items = await widget.database.getItemsPaginatedSorted(
        limit: _pageSize,
        offset: _currentPage * _pageSize,
        searchQuery: searchQuery.isEmpty ? null : searchQuery,
        sortBy: _sortBy, // ✅ استخدام الترتيب المحفوظ
        ascending: _sortAscending,
      );

      setState(() {
        if (refresh) {
          _items = items;
        } else {
          _items.addAll(items);
        }
        _hasMoreData = items.length == _pageSize;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      _showError('فشل تحميل البيانات: $e');
    }
  }

  Future<void> _loadMoreItems() async {
    _currentPage++;
    await _loadItems();
  }

  Future<void> _searchItems(String query) async {
    await _loadItems(refresh: true);
  }

  // ✅ تغيير الترتيب
  void _changeSortOrder(String newSortBy) {
    setState(() {
      if (_sortBy == newSortBy) {
        // نفس العمود - عكس الاتجاه
        _sortAscending = !_sortAscending;
      } else {
        // عمود جديد - ابدأ بالتصاعدي
        _sortBy = newSortBy;
        _sortAscending = true;
      }
    });
    
    // إعادة تحميل البيانات بالترتيب الجديد
    _loadItems(refresh: true);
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

  // دالة للبحث عن منتج بالكود وفتح dialog لإضافته لو مش موجود
  Future<void> _searchAndAddIfNotFound(String code) async {
    if (code.isEmpty) return;
    
    try {
      // ✅ 1. البحث عن المنتج بالكود العادي
      Item? item = await widget.database.getItemByCode(code);
      
      // ✅ 2. إذا لم يُعثر عليه، ابحث بباركود العرض
      if (item == null) {
        item = await widget.database.getItemByBundleBarcode(code);
      }
      
      if (item != null) {
        // المنتج موجود - فتح dialog للتعديل/إضافة كمية
        if (mounted) {
          _showItemDialog(item: item);
        }
      } else {
        // المنتج مش موجود - فتح dialog لإضافة منتج جديد
        if (mounted) {
          _showItemDialog(scannedCode: code);
        }
      }
    } catch (e) {
      if (mounted) {
        _showError('حدث خطأ أثناء البحث: $e');
      }
    }
  }

  // ✅ تسجيل بضاعة واردة (طلبية جديدة)
  Future<void> _openNewPurchaseOrder() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => NewPurchaseOrderScreen(
          database: widget.database,
          currentUser: widget.currentUser,
        ),
      ),
    );
    if (saved == true) {
      await _loadItems(refresh: true);
    }
  }

  // ✅ قائمة الطلبيات
  Future<void> _openPurchaseOrders() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => PurchaseOrdersScreen(
          database: widget.database,
          currentUser: widget.currentUser,
        ),
      ),
    );
    await _loadItems(refresh: true);
  }

  // ✅ طباعة باركود صنف بعدد قطع يختاره المستخدم
  Future<void> _printItemBarcodes(Item item) async {
    final controller = TextEditingController(text: '1');
    final qty = await showOwnedDialog<int>(
      context: context,
      controllers: [controller],
      builder: (ctx) => AlertDialog(
        title: Text('طباعة باركود: ${item.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'الكود: ${item.code} • السعر: ${item.price.toStringAsFixed(2)} ج.م',
              style: TextStyle(fontSize: 13, color: Colors.grey[700]),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'عدد الملصقات',
                border: OutlineInputBorder(),
                suffixText: 'ملصق',
              ),
              onSubmitted: (value) {
                final n = int.tryParse(value);
                if (n != null && n > 0) Navigator.pop(ctx, n);
              },
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton.icon(
            onPressed: () {
              final n = int.tryParse(controller.text.trim());
              if (n == null || n <= 0) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('أدخل عدداً صحيحاً أكبر من صفر'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              Navigator.pop(ctx, n);
            },
            icon: const Icon(Icons.print),
            label: const Text('طباعة'),
          ),
        ],
      ),
    );
    if (qty == null || qty <= 0) return;
    if (!mounted) return;

    final variant = [
      if (item.color != null && item.color!.trim().isNotEmpty) item.color!.trim(),
      if (item.size != null && item.size!.trim().isNotEmpty) item.size!.trim(),
    ].join(' / ');

    await LabelPrinter.printLabels(
      context,
      LabelPrinter.repeat(
        LabelData(
          code: item.code,
          name: item.name,
          variant: variant.isEmpty ? null : variant,
          price: item.price,
        ),
        qty,
      ),
    );
  }

  Future<void> _deleteItem(Item item) async {
    // ✅ الحذف لا يمس الفواتير القديمة، لكن الصنف المحذوف يختفي من حساب
    // المكسب الفعلي للفواتير القديمة ومن المرتجعات، فنوضّح ذلك قبل الحذف
    var salesCount = 0;
    try {
      salesCount = await widget.database.countSaleItemsForItem(item.id);
    } catch (_) {
      salesCount = 0;
    }

    if (!mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('هل أنت متأكد من حذف "${item.name}"؟'),
            if (salesCount > 0) ...[
              const SizedBox(height: 12),
              Text(
                'هذا الصنف موجود في $salesCount سطر بيع سابق.\n'
                'الفواتير نفسها لن تتأثر، لكن المكسب الفعلي لهذه الفواتير سيفقد سعر شراء الصنف، '
                'ولن تستطيع إرجاعه من شاشة المرتجعات.\n\n'
                'البديل الأفضل: اجعل الكمية صفر بدل الحذف.',
                style: const TextStyle(color: Colors.red, fontSize: 13),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        await widget.database.deleteItem(item.id);
        _showSuccess('تم حذف الصنف بنجاح');
        await _loadItems(refresh: true);
      } catch (e) {
        _showError('فشل الحذف: $e');
      }
    }
  }

  void _showItemDialog({Item? item, String? scannedCode}) {
    final codeController = TextEditingController(text: scannedCode ?? item?.code ?? '');
    final nameController = TextEditingController(text: item?.name ?? '');
    
    // ✅ Selected values for dropdowns
    String? selectedColor = item?.color;
    String? selectedSize = item?.size;
    
    final priceController = TextEditingController(text: item?.price.toString() ?? '');
    final purchasePriceController = TextEditingController(text: item?.purchasePrice?.toString() ?? ''); // ✅ NEW
    final stockController = TextEditingController(text: item?.stockQty.toString() ?? '0');
    final newStockController = TextEditingController(); // للكمية الجديدة
    
    // Bundle/Offer controllers
    final bundleBarcodeController = TextEditingController(text: item?.bundleBarcode ?? '');
    final bundleQtyController = TextEditingController(text: item?.bundleQty?.toString() ?? '');
    final bundlePriceController = TextEditingController(text: item?.bundlePrice?.toString() ?? '');
    final bundlePurchasePriceController = TextEditingController(text: item?.bundlePurchasePrice?.toString() ?? ''); // ✅ NEW
    
    final formKey = GlobalKey<FormState>();
    
    // تعطيل تعديل الكود إذا كان المنتج موجود
    final bool isExistingItem = item != null;
    
    // State for showing bundle section (DISABLED - not needed for shoes/bags)
    bool showBundleSection = false; // Always false - bundle feature disabled

    // ✅ لو الدايلوج هو اللي فتح الأسعار، ترجع مخفية بمجرد غلقه
    final wasCostVisible = CostVisibility.instance.visible;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Container(
          width: 600,
          constraints: const BoxConstraints(maxHeight: 700),
          child: StatefulBuilder(
            builder: (context, setDialogState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(4),
                        topRight: Radius.circular(4),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isExistingItem ? Icons.edit : Icons.add_box,
                          color: Colors.white,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            isExistingItem ? 'تعديل/إضافة كمية' : 'إضافة صنف جديد',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  
                  // Content
                  Expanded(
                    child: Form(
                      key: formKey,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ===== BASIC INFO SECTION =====
                            const Text(
                              'معلومات المنتج الأساسية',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppPalette.brand,
                              ),
                            ),
                            const Divider(),
                            const SizedBox(height: 12),
                            
                            // ✅ CODE IS AUTO-GENERATED - Hidden from user
                            /* CODE FIELD REMOVED - Auto-generated on save
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: codeController,
                                    decoration: const InputDecoration(
                                      labelText: 'الكود/الباركود *',
                                      border: OutlineInputBorder(),
                                      prefixIcon: Icon(Icons.qr_code),
                                    ),
                                    onTap: _switchToArabicKeyboard,
                                    validator: (v) => (v?.isEmpty ?? true) ? 'مطلوب' : null,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Tooltip(
                                  message: 'توليد باركود تلقائي',
                                  child: IconButton(
                                    onPressed: () {
                                      final generatedCode = '${DateTime.now().millisecondsSinceEpoch}';
                                      codeController.text = generatedCode;
                                    },
                                    icon: const Icon(Icons.auto_awesome, color: AppPalette.brand),
                                    style: IconButton.styleFrom(
                                      backgroundColor: AppPalette.brandTint,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            */
                            
                            // Show barcode for existing items (read-only)
                            if (isExistingItem) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.grey.shade300),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.qr_code, color: AppPalette.brand),
                                    const SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'الباركود',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey,
                                          ),
                                        ),
                                        Text(
                                          codeController.text,
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            color: AppPalette.brand,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            
                            // Name (full width)
                            TextFormField(
                              controller: nameController,
                              decoration: const InputDecoration(
                                labelText: 'اسم الصنف *',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.inventory_2),
                              ),
                              validator: (v) => (v?.isEmpty ?? true) ? 'مطلوب' : null,
                            ),
                            const SizedBox(height: 16),
                            
                            // ✅ Color and Size (Dropdowns with "Add New" option)
                            Row(
                              children: [
                                // Color Dropdown
                                Expanded(
                                  child: FutureBuilder<List<AvailableColor>>(
                                    key: ValueKey('color_dropdown_$selectedColor'), // Force rebuild
                                    future: widget.database.getAllColors(),
                                    builder: (context, snapshot) {
                                      if (!snapshot.hasData) {
                                        return const CircularProgressIndicator();
                                      }
                                      final colors = snapshot.data ?? [];
                                      // Remove duplicates
                                      final uniqueColors = colors.map((c) => c.colorName).toSet().toList();
                                      
                                      return DropdownButtonFormField<String>(
                                        value: selectedColor,
                                        decoration: const InputDecoration(
                                          labelText: 'اللون (اختياري)',
                                          border: OutlineInputBorder(),
                                          prefixIcon: Icon(Icons.palette, color: Colors.purple),
                                        ),
                                        items: [
                                          const DropdownMenuItem(value: null, child: Text('-- اختر اللون --')),
                                          ...uniqueColors.map((colorName) => DropdownMenuItem(
                                            value: colorName,
                                            child: Text(colorName),
                                          )),
                                          const DropdownMenuItem(
                                            value: '__ADD_NEW__',
                                            child: Row(
                                              children: [
                                                Icon(Icons.add_circle, color: Colors.green, size: 18),
                                                SizedBox(width: 8),
                                                Text('+ إضافة لون جديد', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                                              ],
                                            ),
                                          ),
                                        ],
                                        onChanged: (value) async {
                                          if (value == '__ADD_NEW__') {
                                            // Show dialog to add new color
                                            final newColor = await _showAddNewDialog(context, 'لون');
                                            if (newColor != null && newColor.trim().isNotEmpty) {
                                              await widget.database.insertColor(newColor.trim());
                                              setDialogState(() {
                                                selectedColor = newColor.trim();
                                              });
                                            }
                                          } else {
                                            setDialogState(() {
                                              selectedColor = value;
                                            });
                                          }
                                        },
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 16),
                                // Size Dropdown
                                Expanded(
                                  child: FutureBuilder<List<AvailableSize>>(
                                    key: ValueKey('size_dropdown_$selectedSize'), // Force rebuild
                                    future: widget.database.getAllSizes(),
                                    builder: (context, snapshot) {
                                      if (!snapshot.hasData) {
                                        return const CircularProgressIndicator();
                                      }
                                      final sizes = snapshot.data ?? [];
                                      // Remove duplicates
                                      final uniqueSizes = sizes.map((s) => s.sizeName).toSet().toList();
                                      
                                      return DropdownButtonFormField<String>(
                                        value: selectedSize,
                                        decoration: const InputDecoration(
                                          labelText: 'المقاس (اختياري)',
                                          border: OutlineInputBorder(),
                                          prefixIcon: Icon(Icons.straighten, color: Colors.orange),
                                        ),
                                        items: [
                                          const DropdownMenuItem(value: null, child: Text('-- اختر المقاس --')),
                                          ...uniqueSizes.map((sizeName) => DropdownMenuItem(
                                            value: sizeName,
                                            child: Text(sizeName),
                                          )),
                                          const DropdownMenuItem(
                                            value: '__ADD_NEW__',
                                            child: Row(
                                              children: [
                                                Icon(Icons.add_circle, color: Colors.green, size: 18),
                                                SizedBox(width: 8),
                                                Text('+ إضافة مقاس جديد', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                                              ],
                                            ),
                                          ),
                                        ],
                                        onChanged: (value) async {
                                          if (value == '__ADD_NEW__') {
                                            // Show dialog to add new size
                                            final newSize = await _showAddNewDialog(context, 'مقاس');
                                            if (newSize != null && newSize.trim().isNotEmpty) {
                                              await widget.database.insertSize(newSize.trim());
                                              setDialogState(() {
                                                selectedSize = newSize.trim();
                                              });
                                            }
                                          } else {
                                            setDialogState(() {
                                              selectedSize = value;
                                            });
                                          }
                                        },
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            
                            // Price + Stock
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: priceController,
                                    decoration: const InputDecoration(
                                      labelText: 'سعر القطعة الواحدة *',
                                      border: OutlineInputBorder(),
                                      suffixText: 'ج.م',
                                      prefixIcon: Icon(Icons.attach_money),
                                      helperText: 'سعر البيع بالقطاعي',
                                    ),
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                                    validator: (v) => (v?.isEmpty ?? true) ? 'مطلوب' : null,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: TextFormField(
                                    controller: stockController,
                                    decoration: InputDecoration(
                                      labelText: isExistingItem ? 'الكمية الحالية' : 'الكمية',
                                      border: const OutlineInputBorder(),
                                      prefixIcon: const Icon(Icons.inventory),
                                      helperText: isExistingItem ? 'يمكنك تعديلها مباشرة' : 'عدد القطع',
                                    ),
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            
                            // ✅ Row 4: سعر الشراء (مخفي ومقفول لحد ما يتفتح بكود العرض)
                            CostAware(
                              builder: (context, visible) {
                                if (!visible) {
                                  return InkWell(
                                    onTap: () async {
                                      await requestCostUnlock(context);
                                    },
                                    borderRadius: AppRadius.smAll,
                                    child: InputDecorator(
                                      decoration: InputDecoration(
                                        labelText: 'سعر الشراء (الجملة)',
                                        border: const OutlineInputBorder(),
                                        prefixIcon: const Icon(Icons.lock_outline, color: AppPalette.muted),
                                        suffixIcon: IconButton(
                                          tooltip: 'عرض سعر الشراء',
                                          icon: const Icon(Icons.visibility_off_outlined, color: AppPalette.muted),
                                          onPressed: () async {
                                            await requestCostUnlock(context);
                                          },
                                        ),
                                        helperText: 'مخفي - اضغط علامة العين وأدخل الرمز لعرضه وتعديله',
                                      ),
                                      child: const Text(
                                        CostVisibility.mask,
                                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppPalette.muted),
                                      ),
                                    ),
                                  );
                                }
                                return TextFormField(
                                  controller: purchasePriceController,
                                  decoration: InputDecoration(
                                    labelText: 'سعر الشراء (الجملة) - اختياري',
                                    border: const OutlineInputBorder(),
                                    suffixText: 'ج.م',
                                    prefixIcon: const Icon(Icons.shopping_cart, color: Colors.green),
                                    helperText: 'السعر الذي اشتريت به المنتج (للتقارير)',
                                    suffixIcon: IconButton(
                                      tooltip: 'إخفاء سعر الشراء',
                                      icon: const Icon(Icons.visibility_outlined, color: AppPalette.muted),
                                      onPressed: () => CostVisibility.instance.setVisible(false),
                                    ),
                                  ),
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                                );
                              },
                            ),
                            
                            // Add new stock (for existing items)
                            if (isExistingItem) ...[
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: newStockController,
                                decoration: const InputDecoration(
                                  labelText: 'أو أضف كمية جديدة',
                                  border: OutlineInputBorder(),
                                  hintText: 'أدخل الكمية المراد إضافتها',
                                  prefixIcon: Icon(Icons.add_box, color: Colors.green),
                                  helperText: 'سيتم إضافة هذه الكمية للكمية الحالية',
                                ),
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                autofocus: true,
                              ),
                            ],
                            
                            const SizedBox(height: 24),
                            
                            // ===== BUNDLE/OFFER SECTION ===== (HIDDEN - Not needed for shoes/bags)
                            /* BUNDLE FEATURE DISABLED
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'العروض',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.orange.shade700,
                                    ),
                                  ),
                                ),
                                ElevatedButton.icon(
                                  onPressed: () {
                                    setDialogState(() {
                                      showBundleSection = true;
                                    });
                                  },
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text('إضافة عرض'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.orange,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  ),
                                ),
                              ],
                            ),
                            */ // END BUNDLE SECTION
                            const Divider(),
                            
                            if (showBundleSection) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.orange.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.orange.shade200),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(Icons.card_giftcard, color: Colors.orange),
                                            const SizedBox(width: 8),
                                            Text(
                                              'بيانات العرض',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Colors.orange.shade900,
                                              ),
                                            ),
                                          ],
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.close, color: Colors.red, size: 20),
                                          onPressed: () {
                                            setDialogState(() {
                                              showBundleSection = false;
                                              bundleBarcodeController.clear();
                                              bundleQtyController.clear();
                                              bundlePriceController.clear();
                                            });
                                          },
                                          tooltip: 'حذف العرض',
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'مثال: لفة صابون بها 4 قطع، سعر القطعة 15 ج، سعر اللفة 50 ج',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade700,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    
                                    // Bundle Barcode
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextFormField(
                                            controller: bundleBarcodeController,
                                            decoration: const InputDecoration(
                                              labelText: 'باركود العرض',
                                              border: OutlineInputBorder(),
                                              filled: true,
                                              fillColor: Colors.white,
                                              prefixIcon: Icon(Icons.qr_code_2),
                                              helperText: 'الباركود الخاص باللفة/العرض الكامل',
                                            ),
                                            onTap: _switchToArabicKeyboard, // ✅ Switch to Arabic
                                            validator: (v) {
                                              if (showBundleSection && (v?.isEmpty ?? true)) {
                                                return 'مطلوب عند تفعيل العرض';
                                              }
                                              return null;
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Tooltip(
                                          message: 'توليد باركود تلقائي للعرض',
                                          child: IconButton(
                                            onPressed: () {
                                              final generatedCode = '${DateTime.now().millisecondsSinceEpoch}';
                                              setDialogState(() {
                                                bundleBarcodeController.text = generatedCode;
                                              });
                                            },
                                            icon: const Icon(Icons.auto_awesome, color: Colors.orange),
                                            style: IconButton.styleFrom(
                                              backgroundColor: Colors.orange.shade100,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    
                                    // Row: Bundle Qty + Bundle Price
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextFormField(
                                            controller: bundleQtyController,
                                            decoration: const InputDecoration(
                                              labelText: 'عدد القطع في العرض',
                                              border: OutlineInputBorder(),
                                              filled: true,
                                              fillColor: Colors.white,
                                              prefixIcon: Icon(Icons.numbers),
                                              helperText: 'مثال: 4 قطع',
                                            ),
                                            keyboardType: TextInputType.number,
                                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                            validator: (v) {
                                              if (showBundleSection && (v?.isEmpty ?? true)) {
                                                return 'مطلوب';
                                              }
                                              if (showBundleSection && int.tryParse(v!) == null) {
                                                return 'رقم غير صحيح';
                                              }
                                              return null;
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: TextFormField(
                                            controller: bundlePriceController,
                                            decoration: const InputDecoration(
                                              labelText: 'سعر العرض',
                                              border: OutlineInputBorder(),
                                              filled: true,
                                              fillColor: Colors.white,
                                              suffixText: 'ج.م',
                                              prefixIcon: Icon(Icons.local_offer),
                                              helperText: 'مثال: 50 ج',
                                            ),
                                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                                            validator: (v) {
                                              if (showBundleSection && (v?.isEmpty ?? true)) {
                                                return 'مطلوب';
                                              }
                                              if (showBundleSection && double.tryParse(v!) == null) {
                                                return 'رقم غير صحيح';
                                              }
                                              return null;
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    
                                    // ✅ Bundle Purchase Price (optional)
                                    TextFormField(
                                      controller: bundlePurchasePriceController,
                                      decoration: const InputDecoration(
                                        labelText: 'سعر شراء العرض (الجملة) - اختياري',
                                        border: OutlineInputBorder(),
                                        filled: true,
                                        fillColor: Colors.white,
                                        suffixText: 'ج.م',
                                        prefixIcon: Icon(Icons.shopping_cart, color: Colors.green),
                                        helperText: 'السعر الذي اشتريت به العرض',
                                      ),
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                                    ),
                                    
                                    const SizedBox(height: 12),
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: AppPalette.brandTint,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.info_outline, size: 18, color: AppPalette.brandDeep),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'عند مسح باركود العرض في نقطة البيع، سيتم خصم الكمية الكاملة بسعر العرض',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: AppPalette.brandDeep,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  
                  // Footer Actions
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      border: Border(top: BorderSide(color: Colors.grey.shade300)),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        // ✅ طباعة باركود الصنف من نافذة التفاصيل
                        if (isExistingItem) ...[
                          OutlinedButton.icon(
                            onPressed: () async {
                              final Item existing = item;
                              final current = await widget.database.getItemById(existing.id);
                              if (!context.mounted) return;
                              await _printItemBarcodes(current ?? existing);
                            },
                            icon: const Icon(Icons.print),
                            label: const Text('طباعة باركود', style: TextStyle(fontSize: 15)),
                          ),
                          const SizedBox(width: 12),
                        ],
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('إلغاء', style: TextStyle(fontSize: 16)),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          onPressed: () async {
                            if (!formKey.currentState!.validate()) return;
                            try {
                              final newPrice = double.tryParse(priceController.text.trim());
                              if (newPrice == null) {
                                _showError('سعر القطعة غير صحيح');
                                return;
                              }

                              // ✅ سعر الشراء (اختياري)
                              final purchasePrice = purchasePriceController.text.trim().isNotEmpty
                                  ? double.tryParse(purchasePriceController.text.trim())
                                  : null;

                              final typedCode = codeController.text.trim();

                              if (item == null) {
                                // ===== صنف جديد =====
                                final stock = stockController.text.trim().isEmpty
                                    ? 0
                                    : int.parse(stockController.text);

                                // ✅ نحافظ على الكود الممسوح/المكتوب إن وجد، وإلا نولّد كوداً فريداً
                                var itemCode = typedCode.isNotEmpty
                                    ? typedCode
                                    : await widget.database.generateUniqueItemCode();

                                var inserted = false;
                                Object? lastError;
                                for (var attempt = 0; attempt < 5 && !inserted; attempt++) {
                                  try {
                                    await widget.database.insertItem(
                                      ItemsCompanion.insert(
                                        code: itemCode,
                                        name: nameController.text.trim(),
                                        color: drift.Value(selectedColor),
                                        size: drift.Value(selectedSize),
                                        price: newPrice,
                                        purchasePrice: drift.Value(purchasePrice),
                                        stockQty: drift.Value(stock),
                                        updatedAt: drift.Value(DateTime.now()),
                                      ),
                                    );
                                    inserted = true;
                                  } catch (e) {
                                    lastError = e;
                                    final isUnique =
                                        e.toString().toLowerCase().contains('unique');
                                    // الكود مكتوب/ممسوح بواسطة المستخدم: لا نغيّره، نبلّغه بالسبب
                                    if (!isUnique || typedCode.isNotEmpty) rethrow;
                                    // الكود المولّد تصادف: نولّد غيره ونحاول مرة أخرى
                                    itemCode = await widget.database.generateUniqueItemCode();
                                  }
                                }
                                if (!inserted) {
                                  throw lastError ?? Exception('فشل حفظ الصنف');
                                }
                                _showSuccess('تمت إضافة الصنف بنجاح');
                              } else {
                                // ===== تعديل صنف موجود =====
                                // ✅ نقرأ الصف الحالي من قاعدة البيانات (كمية حديثة)
                                // ثم نكتب الحقول المعدّلة فقط، فلا نفقد اللون أو المقاس
                                // أو سعر الشراء أو تاريخ الإنشاء أو بيانات العروض
                                final fresh = await widget.database.getItemById(item.id);
                                if (fresh == null) {
                                  _showError('الصنف غير موجود في المخزن');
                                  return;
                                }

                                final additionalStock = newStockController.text.trim().isEmpty
                                    ? 0
                                    : int.parse(newStockController.text);

                                // الكمية المعروضة في الحقل هي المصدر: نأخذها كما هي
                                // وإن أضاف المستخدم كمية جديدة نضيفها فوق الكمية الحديثة
                                // وإذا لم يعدّل الحقل نستخدم الكمية الحديثة من القاعدة
                                // حتى لا نكتب فوق بيع حدث والنافذة مفتوحة
                                final stockField = int.parse(stockController.text);
                                final userChangedStockField = stockField != item.stockQty;
                                final finalStock = additionalStock > 0
                                    ? fresh.stockQty + additionalStock
                                    : (userChangedStockField
                                        ? stockField
                                        : fresh.stockQty);

                                final successMessage = additionalStock > 0
                                    ? 'تم تحديث الصنف وإضافة $additionalStock قطعة - الإجمالي: $finalStock'
                                    : 'تم تحديث بيانات الصنف - الكمية: $finalStock';

                                await widget.database.updateItem(
                                  fresh.toCompanion(true).copyWith(
                                    code: drift.Value(
                                        typedCode.isNotEmpty ? typedCode : fresh.code),
                                    name: drift.Value(nameController.text.trim()),
                                    color: drift.Value(selectedColor),
                                    size: drift.Value(selectedSize),
                                    price: drift.Value(newPrice),
                                    purchasePrice: drift.Value(purchasePrice),
                                    stockQty: drift.Value(finalStock),
                                    updatedAt: drift.Value(DateTime.now()),
                                  ),
                                );
                                _showSuccess(successMessage);
                              }
                              _loadItems(refresh: true);
                              if (context.mounted) Navigator.pop(context);
                            } catch (e) {
                              final message = e.toString().toLowerCase().contains('unique')
                                  ? 'هذا الكود مستخدم بالفعل لصنف آخر'
                                  : 'حدث خطأ: $e';
                              _showError(message);
                            }
                          },
                          icon: Icon(isExistingItem ? Icons.save : Icons.add),
                          label: Text(
                            isExistingItem ? 'حفظ التعديلات' : 'إضافة الصنف',
                            style: const TextStyle(fontSize: 16),
                          ),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ).whenComplete(() {
      if (!wasCostVisible) CostVisibility.instance.setVisible(false);
    });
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
        title: AppPageTitle(
          title: 'المخزن',
          subtitle: 'الأصناف المعروضة: ${_items.length}',
        ),
        actions: [
          // ✅ زر الترتيب
          PopupMenuButton<String>(
            tooltip: 'ترتيب',
            onSelected: (value) => _changeSortOrder(value),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'name',
                child: Row(
                  children: [
                    Icon(
                      _sortBy == 'name'
                          ? (_sortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                          : Icons.sort_by_alpha,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'الاسم ${_sortBy == 'name' ? (_sortAscending ? '↑' : '↓') : ''}',
                      style: TextStyle(
                        fontWeight: _sortBy == 'name' ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'price',
                child: Row(
                  children: [
                    Icon(
                      _sortBy == 'price'
                          ? (_sortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                          : Icons.attach_money,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'السعر ${_sortBy == 'price' ? (_sortAscending ? '↑' : '↓') : ''}',
                      style: TextStyle(
                        fontWeight: _sortBy == 'price' ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'stockQty',
                child: Row(
                  children: [
                    Icon(
                      _sortBy == 'stockQty'
                          ? (_sortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                          : Icons.inventory,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'الكمية ${_sortBy == 'stockQty' ? (_sortAscending ? '↑' : '↓') : ''}',
                      style: TextStyle(
                        fontWeight: _sortBy == 'stockQty' ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
              child: Row(
                children: [
                  Icon(Icons.sort, size: 18, color: AppPalette.inkSoft),
                  SizedBox(width: 6),
                  Text('ترتيب', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppPalette.inkSoft)),
                  SizedBox(width: 2),
                  Icon(Icons.expand_more, size: 16, color: AppPalette.muted),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          // ✅ إظهار/إخفاء أسعار الشراء (رمز بسيط، ليس حماية)
          CostAware(
            builder: (context, visible) => AppBarAction(
              icon: visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
              label: visible ? 'إخفاء أسعار الشراء' : 'أسعار الشراء',
              onPressed: _toggleCostVisibility,
            ),
          ),
          AppBarAction(
            icon: Icons.receipt_long,
            label: 'الطلبيات',
            onPressed: _openPurchaseOrders,
          ),
          AppBarAction(
            icon: Icons.refresh,
            label: 'تحديث',
            onPressed: () => _loadItems(refresh: true),
          ),
          const SizedBox(width: AppSpace.sm),
          AppBarPrimaryAction(
            // ✅ زر الإضافة أصبح: تسجيل بضاعة واردة (طلبية)
            icon: Icons.add,
            label: 'طلبية جديدة',
            onPressed: _openNewPurchaseOrder,
          ),
          const SizedBox(width: AppSpace.xl),
        ],
      ),
      body: Column(
        children: [
          // ===== شريط الأدوات =====
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.md),
            child: Row(
              children: [
                Expanded(
                  child: AppSearchField(
                    controller: _searchController,
                    hint: 'ابحث بالكود أو الاسم (Enter للبحث الدقيق)...',
                    onTap: _switchToArabicKeyboard, // ✅ Switch to Arabic on tap
                    onChanged: (query) {
                      if (query.isEmpty || query.length >= 2) {
                        _searchItems(query);
                      }
                    },
                    onSubmitted: (query) {
                      // عند الضغط على Enter - البحث الدقيق بالكود
                      final code = query.trim();
                      if (code.isNotEmpty) {
                        _searchAndAddIfNotFound(code);
                      }
                    },
                    trailing: _searchController.text.isNotEmpty
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.add_circle, color: AppPalette.success, size: 20),
                                onPressed: () {
                                  final code = _searchController.text.trim();
                                  if (code.isNotEmpty) {
                                    _searchAndAddIfNotFound(code);
                                  }
                                },
                                tooltip: 'إضافة منتج بهذا الكود',
                              ),
                              IconButton(
                                icon: const Icon(Icons.clear, size: 20),
                                onPressed: () {
                                  _searchController.clear();
                                  _loadItems(refresh: true);
                                },
                              ),
                            ],
                          )
                        : null,
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                AppStat(
                  icon: Icons.inventory_2_outlined,
                  label: 'أصناف معروضة',
                  value: '${_items.length}',
                  accent: AppPalette.muted,
                ),
                const SizedBox(width: AppSpace.sm),
                AppStat(
                  icon: Icons.warning_amber_rounded,
                  label: 'قاربت النفاد',
                  value: '${_items.where((i) => i.stockQty <= 10).length}',
                  accent: AppPalette.warning,
                ),
              ],
            ),
          ),

          // ===== رأس الجدول =====
          const AppTableHeader(
            cells: [
              Expanded(flex: 4, child: Text('الصنف', style: AppText.tableHeader)),
              SizedBox(width: 118, child: Text('الكود', style: AppText.tableHeader)),
              SizedBox(width: 132, child: Text('اللون / المقاس', style: AppText.tableHeader)),
              SizedBox(width: 108, child: Text('السعر', style: AppText.tableHeader)),
              SizedBox(width: 108, child: Text('سعر الشراء', style: AppText.tableHeader)),
              SizedBox(width: 100, child: Text('المخزون', style: AppText.tableHeader)),
              SizedBox(width: 40, child: SizedBox.shrink()),
            ],
          ),

          // ===== القائمة =====
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _loadItems(refresh: true),
              child: _items.isEmpty && !_isLoading
                  ? const AppEmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: 'لا توجد أصناف',
                      subtitle: 'سجّل طلبية جديدة أو ابحث بكود صنف لإضافته.',
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      itemCount: _items.length + (_hasMoreData ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == _items.length) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.all(16.0),
                              child: CircularProgressIndicator(),
                            ),
                          );
                        }
                        return _buildItemCard(_items[index]);
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  /// ✅ عين أسعار الشراء: أول ضغطة تطلب الرمز، وبعد كشفها الضغطة الثانية تخفيها.
  Future<void> _toggleCostVisibility() async {
    final costVisibility = CostVisibility.instance;

    if (costVisibility.visible) {
      costVisibility.setVisible(false);
      return;
    }

    await requestCostUnlock(context);
  }

  Widget _buildItemCard(Item item) {
    final hasBundle = item.bundleBarcode != null && item.bundleBarcode!.isNotEmpty;
    final hasVariant = (item.color ?? '').trim().isNotEmpty || (item.size ?? '').trim().isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showItemDialog(item: item),
        hoverColor: AppPalette.hover,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppPalette.border)),
          ),
          child: Row(
            children: [
              // ===== الصنف =====
              Expanded(
                flex: 4,
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: hasBundle ? AppPalette.warningTint : AppPalette.brandTint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: hasBundle
                          ? const Icon(Icons.card_giftcard, size: 16, color: AppPalette.warning)
                          : Text(
                              item.name.trim().isEmpty ? '؟' : item.name.trim().characters.first,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppPalette.brandDeep,
                              ),
                            ),
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppPalette.ink,
                            ),
                          ),
                          if (hasBundle)
                            Text(
                              'عرض: ${item.bundleQty} قطع ب ${item.bundlePrice?.toStringAsFixed(2) ?? '-'} ج.م',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppPalette.warning,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ===== الكود =====
              SizedBox(
                width: 118,
                child: Text(
                  item.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppPalette.muted,
                  ),
                ),
              ),

              // ===== اللون / المقاس =====
              SizedBox(
                width: 132,
                child: hasVariant
                    ? Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          if ((item.color ?? '').trim().isNotEmpty)
                            AppBadge(
                              label: item.color!.trim(),
                              tone: AppBadgeTone.info,
                              icon: Icons.palette_outlined,
                            ),
                          if ((item.size ?? '').trim().isNotEmpty)
                            AppBadge(
                              label: item.size!.trim(),
                              tone: AppBadgeTone.neutral,
                              icon: Icons.straighten,
                            ),
                        ],
                      )
                    : const Text('—', style: AppText.muted),
              ),

              // ===== السعر =====
              SizedBox(
                width: 108,
                child: Text(
                  '${item.price.toStringAsFixed(2)} ج.م',
                  style: AppText.number,
                ),
              ),

              // ===== سعر الشراء (مخفي لحد ما يتفتح من زرار أسعار الشراء) =====
              SizedBox(
                width: 108,
                child: CostText(
                  item.purchasePrice != null
                      ? '${item.purchasePrice!.toStringAsFixed(2)} ج.م'
                      : '—',
                  style: AppText.number.copyWith(color: AppPalette.muted),
                ),
              ),

              // ===== المخزون =====
              SizedBox(
                width: 100,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppBadge(
                    label: '${item.stockQty}',
                    icon: Icons.inventory_2_outlined,
                    tone: item.stockQty > 10
                        ? AppBadgeTone.success
                        : item.stockQty > 0
                            ? AppBadgeTone.warning
                            : AppBadgeTone.danger,
                  ),
                ),
              ),

              // ===== الإجراءات =====
              SizedBox(
                width: 40,
                child: PopupMenuButton(
                  tooltip: 'خيارات',
                  icon: const Icon(Icons.more_vert, size: 18),
                  itemBuilder: (context) => [
                    const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit, size: 20), SizedBox(width: 8), Text('تعديل')])),
                    const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete, size: 20, color: Colors.red), SizedBox(width: 8), Text('حذف', style: TextStyle(color: Colors.red))])),
                  ],
                  onSelected: (value) {
                    if (value == 'edit') _showItemDialog(item: item);
                    if (value == 'delete') _deleteItem(item);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ Dialog to add new color or size
  Future<String?> _showAddNewDialog(BuildContext context, String type) async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('إضافة $type جديد'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'اسم ال$type',
            border: const OutlineInputBorder(),
            hintText: type == 'لون' ? 'مثال: أحمر، أسود' : 'مثال: 42، XL',
          ),
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              Navigator.pop(context, value.trim());
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                Navigator.pop(context, controller.text.trim());
              }
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }
}
