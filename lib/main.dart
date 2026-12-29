import 'package:flutter/material.dart';
import 'package:drift/drift.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/app_theme.dart';
import 'core/database/app_database.dart';
import 'core/services/auth_service.dart';
import 'core/services/backup_service.dart';
import 'features/auth/activation_screen.dart'; // ✅ إضافة
import 'features/auth/login_screen.dart';
import 'main_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize intl for date formatting
  await initializeDateFormatting('ar', null);
  await initializeDateFormatting('en', null);
  
  // Initialize database first
  final database = AppDatabase();
  
  // Fix admin password if it's wrong
  try {
    final adminUser = await database.getUserByUsername('admin');
    if (adminUser != null) {
      final correctHash = '73a2af8864fc500fa49048bf3003776c19938f360e56bd03663866fb3087884a'; // 2020
      if (adminUser.passwordHash != correctHash) {
        await database.updateUser(
          UsersCompanion.insert(
            id: Value(adminUser.id),
            username: adminUser.username,
            passwordHash: correctHash,
            fullName: adminUser.fullName,
            role: adminUser.role,
          ),
        );
        print('Admin password fixed to 2020!');
      }
    }
    
    // Add sample items if database is empty
    final items = await database.getAllItems();
    if (items.isEmpty) {
      final sampleItems = [
        ItemsCompanion.insert(code: 'P001', name: 'بيبسي كولا 1.5 لتر', price: 15.0, stockQty: const Value(100)),
        ItemsCompanion.insert(code: 'P002', name: 'كوكاكولا 1 لتر', price: 12.0, stockQty: const Value(150)),
        ItemsCompanion.insert(code: 'P003', name: 'ماء معدني', price: 5.0, stockQty: const Value(200)),
        ItemsCompanion.insert(code: 'P004', name: 'شيبسي كبير', price: 10.0, stockQty: const Value(80)),
        ItemsCompanion.insert(code: 'P005', name: 'شوكولاتة سنيكرز', price: 8.0, stockQty: const Value(120)),
        ItemsCompanion.insert(code: 'P006', name: 'علبة تونة', price: 25.0, stockQty: const Value(60)),
        ItemsCompanion.insert(code: 'P007', name: 'أرز 1 كيلو', price: 20.0, stockQty: const Value(50)),
        ItemsCompanion.insert(code: 'P008', name: 'سكر 1 كيلو', price: 18.0, stockQty: const Value(40)),
        ItemsCompanion.insert(code: 'P009', name: 'زيت طعام 1 لتر', price: 35.0, stockQty: const Value(30)),
        ItemsCompanion.insert(code: 'P010', name: 'معكرونة باكيت', price: 12.0, stockQty: const Value(90)),
      ];
      for (var item in sampleItems) {
        await database.insertItem(item);
      }
      print('Sample items added!');
    }
  } catch (e) {
    print('Error fixing admin password: $e');
  }

  // Initialize services
  final authService = AuthService(database);
  final backupService = BackupService(database);

  runApp(ManagementApp(
    database: database,
    authService: authService,
    backupService: backupService,
  ));
}

class ManagementApp extends StatefulWidget {
  final AppDatabase database;
  final AuthService authService;
  final BackupService backupService;

  const ManagementApp({
    super.key,
    required this.database,
    required this.authService,
    required this.backupService,
  });

  @override
  State<ManagementApp> createState() => _ManagementAppState();
}

class _ManagementAppState extends State<ManagementApp> {
  User? _currentUser;
  bool _isLoading = true;
  bool _isActivated = false; // ✅ حالة التفعيل

  @override
  void initState() {
    super.initState();
    _checkActivationAndAuth();
  }

  // ✅ فحص التفعيل أولاً ثم المصادقة
  Future<void> _checkActivationAndAuth() async {
    // فحص التفعيل
    final activated = await ActivationHelper.isActivated();
    
    if (!activated) {
      // لم يتم التفعيل - اعرض شاشة التفعيل
      setState(() {
        _isActivated = false;
        _isLoading = false;
      });
      return;
    }
    
    // تم التفعيل - تابع للمصادقة
    final user = await widget.authService.getCurrentUser();
    setState(() {
      _isActivated = true;
      _currentUser = user;
      _isLoading = false;
    });
  }

  void _onLogin(User user) {
    setState(() {
      _currentUser = user;
    });
  }

  void _onLogout() {
    setState(() {
      _currentUser = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MeXX',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routes: {
        '/login': (context) => LoginScreen(
              database: widget.database,
              authService: widget.authService,
              onLoginSuccess: _onLogin,
            ),
      },
      home: _isLoading
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : !_isActivated
              ? const ActivationScreen() // ✅ شاشة التفعيل أولاً
              : _currentUser == null
                  ? LoginScreen(
                      database: widget.database,
                      authService: widget.authService,
                      onLoginSuccess: _onLogin,
                    )
                  : MainApp(
                      database: widget.database,
                      authService: widget.authService,
                      backupService: widget.backupService,
                      currentUser: _currentUser!,
                      onLogout: _onLogout,
                    ),
    );
  }

  @override
  void dispose() {
    widget.database.close();
    super.dispose();
  }
}
