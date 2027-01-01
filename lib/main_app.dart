import 'package:flutter/material.dart';
import 'core/design/app_shell.dart';
import 'core/utils/dialog_utils.dart';
import 'core/database/app_database.dart';
import 'core/services/auth_service.dart';
import 'core/services/backup_service.dart';
import 'core/services/cost_visibility.dart';
import 'features/inventory/presentation/screens/inventory_screen.dart';
import 'features/inventory/presentation/screens/purchase_orders_screen.dart';
import 'features/suppliers/presentation/screens/suppliers_screen.dart';
import 'features/sales/presentation/screens/pos_screen.dart';
import 'features/sales/presentation/screens/financial_archive_screen.dart';
import 'features/returns/presentation/screens/returns_screen.dart';
import 'features/transfers/presentation/screens/transfers_home_screen.dart';
import 'features/settings/presentation/screens/settings_screen.dart';

class MainApp extends StatefulWidget {
  final AppDatabase database;
  final AuthService authService;
  final BackupService backupService;
  final User currentUser;
  final VoidCallback onLogout;

  const MainApp({
    Key? key,
    required this.database,
    required this.authService,
    required this.backupService,
    required this.currentUser,
    required this.onLogout,
  }) : super(key: key);

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  /// ✅ ترتيب الوجهات في الشريط الجانبي (لازم يطابق ترتيب القائمتين تحت)
  static const int _posIndex = 0;
  static const int _inventoryIndex = 1;
  static const int _archiveIndex = 4;
  static const int _suppliersIndex = 3;

  int _index = _posIndex;

  @override
  void initState() {
    super.initState();
    // ✅ أسعار الشراء تبدأ مخفية كل مرة يفتح التطبيق
    CostVisibility.instance.setVisible(false);
    _scheduleAutoBackup();
  }

  void _scheduleAutoBackup() {
    // Auto backup every day at midnight
    Future.delayed(const Duration(hours: 24), () {
      widget.backupService.autoBackup();
      _scheduleAutoBackup();
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      PosScreen(
        database: widget.database,
        currentUser: widget.currentUser,
        // ✅ الفوكس بيرجع لمربع الاسكان أول ما نقطة البيع تبقى هي الشاشة الظاهرة
        isActive: _index == _posIndex,
      ),
      InventoryScreen(database: widget.database, currentUser: widget.currentUser),
      PurchaseOrdersScreen(database: widget.database, currentUser: widget.currentUser),
      SuppliersScreen(database: widget.database),
      FinancialArchiveScreen(database: widget.database, currentUser: widget.currentUser),
      ReturnsScreen(database: widget.database, currentUser: widget.currentUser),
      TransfersHomeScreen(database: widget.database, currentUser: widget.currentUser),
      SettingsScreen(
        database: widget.database,
        authService: widget.authService,
        backupService: widget.backupService,
        currentUser: widget.currentUser,
        onLogout: widget.onLogout,
      ),
    ];

    return AppShell(
      selectedIndex: _index,
      onSelect: _onDestinationSelected,
      userName: widget.currentUser.fullName,
      userRole: _roleLabel(widget.currentUser.role),
      destinations: const [
        AppDestination(
          label: 'نقطة البيع',
          icon: Icons.point_of_sale_outlined,
          selectedIcon: Icons.point_of_sale,
        ),
        AppDestination(
          label: 'المخزن',
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2,
        ),
        AppDestination(
          label: 'الطلبيات',
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
        ),
        AppDestination(
          label: 'الموردين',
          icon: Icons.local_shipping_outlined,
          selectedIcon: Icons.local_shipping,
        ),
        AppDestination(
          label: 'الأرشيف',
          icon: Icons.archive_outlined,
          selectedIcon: Icons.archive,
        ),
        AppDestination(
          label: 'المرتجعات',
          icon: Icons.assignment_return_outlined,
          selectedIcon: Icons.assignment_return,
        ),
        AppDestination(
          label: 'صادر ووارد',
          icon: Icons.swap_horiz_outlined,
          selectedIcon: Icons.swap_horiz,
        ),
        AppDestination(
          label: 'الإعدادات',
          icon: Icons.settings_outlined,
          selectedIcon: Icons.settings,
        ),
      ],
      child: IndexedStack(index: _index, children: pages),
    );
  }

  /// ✅ اسم الدور بالعربية كما يظهر أسفل الشريط الجانبي
  String _roleLabel(String role) {
    switch (role) {
      case 'admin':
        return 'مدير النظام';
      case 'manager':
        return 'مدير';
      case 'cashier':
        return 'كاشير';
      default:
        return role;
    }
  }

  // ✅ دالة جديدة للتحقق من الباسورد قبل فتح الأرشيف
  Future<void> _onDestinationSelected(int index) async {
    // ✅ أسعار الشراء تتقفل بمجرد الخروج من شاشة المخزن
    if (index != _inventoryIndex) {
      CostVisibility.instance.setVisible(false);
    }
    // ✅ الأرشيف والموردين محميين بباسورد
    if (index == _archiveIndex) {
      final canAccess = await _showPasswordDialog('الأرشيف المالي');
      if (canAccess) {
        setState(() => _index = index);
      }
    } else if (index == _suppliersIndex) {
      final canAccess = await _showPasswordDialog('الموردين');
      if (canAccess) {
        setState(() => _index = index);
      }
    } else {
      setState(() => _index = index);
    }
  }

  Future<bool> _showPasswordDialog(String sectionLabel) async {
    final passwordController = TextEditingController();

    final result = await showOwnedDialog<bool>(
      context: context,
      controllers: [passwordController],
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.lock_outline, color: Colors.orange),
            SizedBox(width: 12),
            Text('صلاحية الدخول'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'يرجى إدخال كلمة المرور للوصول إلى $sectionLabel',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'كلمة المرور',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.vpn_key),
              ),
              autofocus: true,
              onSubmitted: (value) {
                if (value == '2020') {
                  Navigator.of(context).pop(true);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('كلمة المرور غير صحيحة'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              if (passwordController.text == '2020') {
                Navigator.of(context).pop(true);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('كلمة المرور غير صحيحة'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
            ),
            child: const Text('دخول'),
          ),
        ],
      ),
    );
    
    return result ?? false;
  }
}
