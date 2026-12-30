import 'package:flutter/material.dart';
import 'core/database/app_database.dart';
import 'core/services/auth_service.dart';
import 'core/services/backup_service.dart';
import 'features/inventory/presentation/screens/inventory_screen.dart';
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
  int _index = 0;

  @override
  void initState() {
    super.initState();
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
      PosScreen(database: widget.database, currentUser: widget.currentUser),
      InventoryScreen(database: widget.database, currentUser: widget.currentUser),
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

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.point_of_sale_outlined),
            selectedIcon: Icon(Icons.point_of_sale),
            label: 'نقطة البيع',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'المخزن',
          ),
          NavigationDestination(
            icon: Icon(Icons.archive_outlined),
            selectedIcon: Icon(Icons.archive),
            label: 'الأرشيف',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_return_outlined),
            selectedIcon: Icon(Icons.assignment_return),
            label: 'المرتجعات',
          ),
          NavigationDestination(
            icon: Icon(Icons.swap_horiz_outlined),
            selectedIcon: Icon(Icons.swap_horiz),
            label: 'صادر ووارد',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'الإعدادات',
          ),
        ],
        onDestinationSelected: (i) => _onDestinationSelected(i),
      ),
    );
  }
  
  // ✅ دالة جديدة للتحقق من الباسورد قبل فتح الأرشيف
  Future<void> _onDestinationSelected(int index) async {
    // إذا كان الأرشيف (index 2)، اطلب الباسورد
    if (index == 2) {
      final canAccess = await _showPasswordDialog();
      if (canAccess) {
        setState(() => _index = index);
      }
    } else {
      setState(() => _index = index);
    }
  }
  
  Future<bool> _showPasswordDialog() async {
    final passwordController = TextEditingController();
    
    final result = await showDialog<bool>(
      context: context,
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
            const Text(
              'يرجى إدخال كلمة المرور للوصول إلى الأرشيف المالي',
              style: TextStyle(fontSize: 14),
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
