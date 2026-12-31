import 'package:flutter/material.dart';
import 'package:drift/drift.dart' as drift;
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/dialog_utils.dart';

/// ✅ إدارة المحلات: إضافة، تعديل الاسم، تعطيل/تفعيل
/// لا يوجد حذف حتى لا نفقد حركات قديمة
class ShopsScreen extends StatefulWidget {
  final AppDatabase database;

  const ShopsScreen({super.key, required this.database});

  @override
  State<ShopsScreen> createState() => _ShopsScreenState();
}

class _ShopsScreenState extends State<ShopsScreen> {
  List<Shop> _shops = [];
  Map<int, double> _balances = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final shops = await widget.database.getAllShops(includeInactive: true);
      final balances = await widget.database.getShopBalances();
      if (!mounted) return;
      setState(() {
        _shops = shops;
        _balances = balances;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showError('فشل تحميل المحلات: $e');
    }
  }

  Future<void> _addOrRename({Shop? shop}) async {
    final controller = TextEditingController(text: shop?.name ?? '');
    final name = await showOwnedDialog<String>(
      context: context,
      controllers: [controller],
      builder: (ctx) => AlertDialog(
        title: Text(shop == null ? 'إضافة محل' : 'تعديل اسم المحل'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'اسم المحل',
            hintText: 'مثال: روم، تيتو',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) Navigator.pop(ctx, value.trim());
          },
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isEmpty) return;
              Navigator.pop(ctx, value);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    try {
      if (shop == null) {
        final existing = await widget.database.getShopByName(name);
        if (existing != null) {
          _showError('يوجد محل بنفس الاسم بالفعل');
          return;
        }
        await widget.database.insertShop(
          ShopsCompanion.insert(name: name),
        );
      } else {
        await widget.database.updateShop(
          shop.toCompanion(true).copyWith(name: drift.Value(name)),
        );
      }
      await _load();
    } catch (e) {
      _showError(e.toString().toLowerCase().contains('unique')
          ? 'يوجد محل بنفس الاسم بالفعل'
          : 'فشل الحفظ: $e');
    }
  }

  Future<void> _toggleActive(Shop shop) async {
    try {
      await widget.database.updateShop(
        shop.toCompanion(true).copyWith(isActive: drift.Value(!shop.isActive)),
      );
      await _load();
    } catch (e) {
      _showError('فشل التعديل: $e');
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
        title: const Text('المحلات'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ElevatedButton.icon(
              onPressed: () => _addOrRename(),
              icon: const Icon(Icons.add),
              label: const Text('محل جديد'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _shops.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.store_mall_directory, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      const Text(
                        'لا توجد محلات بعد',
                        style: TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'أضف محلاتك (روم، تيتو...) لتبدأ التحويل بينها',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _shops.length,
                  itemBuilder: (context, index) {
                    final shop = _shops[index];
                    final balance = _balances[shop.id] ?? 0;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: shop.isActive
                              ? Theme.of(context).primaryColor.withValues(alpha: 0.1)
                              : Colors.grey.shade300,
                          child: Icon(
                            Icons.store,
                            color: shop.isActive
                                ? Theme.of(context).primaryColor
                                : Colors.grey,
                          ),
                        ),
                        title: Row(
                          children: [
                            Text(
                              shop.name,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: shop.isActive ? null : Colors.grey,
                              ),
                            ),
                            if (!shop.isActive) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade200,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'معطّل',
                                  style: TextStyle(fontSize: 11, color: Colors.grey),
                                ),
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          balance.abs() < 0.01
                              ? 'الرصيد متساوي'
                              : balance > 0
                                  ? 'لك عنده: ${balance.toStringAsFixed(2)} ج.م'
                                  : 'عليك له: ${balance.abs().toStringAsFixed(2)} ج.م',
                          style: TextStyle(
                            fontSize: 12,
                            color: balance > 0
                                ? Colors.green.shade700
                                : balance < 0
                                    ? Colors.red.shade700
                                    : Colors.grey,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'تعديل الاسم',
                              icon: const Icon(Icons.edit),
                              onPressed: () => _addOrRename(shop: shop),
                            ),
                            Switch(
                              value: shop.isActive,
                              onChanged: (_) => _toggleActive(shop),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
