import 'package:flutter/material.dart';
import '../../../../core/design/app_components.dart';
import '../../../../core/design/app_tokens.dart';
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/backup_service.dart';
import 'invoice_settings_page.dart';

class SettingsScreen extends StatefulWidget {
  final AppDatabase database;
  final AuthService authService;
  final BackupService backupService;
  final User currentUser;

  const SettingsScreen({
    Key? key,
    required this.database,
    required this.authService,
    required this.backupService,
    required this.currentUser,
    this.onLogout,
  }) : super(key: key);

  final VoidCallback? onLogout;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  List<BackupInfo> _backups = [];
  bool _isLoadingBackups = false;

  @override
  void initState() {
    super.initState();
    _loadBackups();
  }

  Future<void> _loadBackups() async {
    setState(() => _isLoadingBackups = true);
    final backups = await widget.backupService.getAvailableBackups();
    setState(() {
      _backups = backups;
      _isLoadingBackups = false;
    });
  }

  Future<void> _createBackup() async {
    // استخدام exportBackup مباشرة لفتح file picker
    final result = await widget.backupService.exportBackup();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success ? Colors.green : Colors.red,
      ),
    );

    if (result.success) {
      _loadBackups();
    }
  }

  Future<void> _importBackup() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تحذير'),
        content: const Text(
          'سيتم استبدال البيانات الحالية بالنسخة الاحتياطية.\nهل أنت متأكد؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('استعادة'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final result = await widget.backupService.importBackup();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success ? Colors.green : Colors.red,
      ),
    );

    if (result.success) {
      // Show restart alert
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('إعادة تشغيل مطلوبة'),
          content: const Text(
            'تم استعادة النسخة الاحتياطية بنجاح.\n\n'
            'يرجى إعادة تشغيل التطبيق الآن لإتمام عملية الاستعادة.',
          ),
          icon: const Icon(
            Icons.restart_alt,
            size: 48,
            color: Colors.orange,
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
              },
              child: const Text('حسناً'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _deleteAllItems() async {
    final password = await _showPasswordDialog(
      title: 'تأكيد حذف البضاعة',
      message: 'هذه العملية ستحذف جميع المنتجات من المخزون!\n\nأدخل كلمة المرور للمتابعة:',
    );

    if (password != '369963') {
      if (password != null) {
        _showError('كلمة المرور غير صحيحة');
      }
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.orange),
            SizedBox(width: 12),
            Text('تأكيد نهائي'),
          ],
        ),
        content: const Text(
          'هل أنت متأكد من حذف جميع المنتجات؟\n\n'
          'لن تتمكن من استرجاع البيانات بعد الحذف!',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('حذف الكل'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await widget.database.deleteAllItems();
      if (!mounted) return;
      _showSuccess('تم حذف جميع المنتجات بنجاح');
    } catch (e) {
      if (!mounted) return;
      _showError('فشلت العملية: $e');
    }
  }

  Future<void> _deleteEverything() async {
    final password = await _showPasswordDialog(
      title: 'تأكيد حذف كل شيء',
      message: 'هذه العملية ستحذف جميع البيانات من قاعدة البيانات!\n\n'
          '• المبيعات والفواتير\n'
          '• المنتجات والمخزون\n'
          '• المصروفات والمشتريات\n'
          '• المرتجعات\n'
          '• العملاء والموردين\n'
          '• جميع البيانات الأخرى\n\n'
          'أدخل كلمة المرور للمتابعة:',
    );

    if (password != '369963') {
      if (password != null) {
        _showError('كلمة المرور غير صحيحة');
      }
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.red, size: 32),
            SizedBox(width: 12),
            Text('تحذير خطير!'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'هل أنت متأكد 100% من حذف كل شيء؟',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            SizedBox(height: 12),
            Text(
              'سيتم حذف:\n'
              '✗ جميع الفواتير\n'
              '✗ جميع المنتجات\n'
              '✗ جميع المصروفات\n'
              '✗ جميع المشتريات\n'
              '✗ جميع البيانات المالية\n\n'
              'لن تتمكن من استرجاع أي بيانات بعد الحذف!',
              style: TextStyle(color: Colors.red),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('نعم، احذف كل شيء'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    // ✅ نسخة احتياطية إجبارية قبل الحذف: بتتعمل دايماً، ولو فشلت الحذف مايتمش
    final navigator = Navigator.of(context, rootNavigator: true);
    final progress = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Text('بيتم عمل نسخة احتياطية قبل الحذف...'),
              ),
            ],
          ),
        ),
      ),
    );

    final backup = await widget.backupService.createBackup(prefix: 'pre_wipe');
    if (navigator.canPop()) navigator.pop();
    await progress;

    if (!mounted) return;

    if (!backup.success) {
      _showError('الحذف اتوقف: النسخة الاحتياطية فشلت.\n${backup.message}');
      return;
    }

    try {
      await widget.database.deleteEverything();
      if (!mounted) return;
      _showSuccess(
        'تم حذف جميع البيانات بنجاح. النسخة اللي قبل الحذف محفوظة في «النسخ الاحتياطية» باسم pre_wipe',
      );
    } catch (e) {
      if (!mounted) return;
      _showError('فشلت العملية: $e');
    }
  }

  Future<String?> _showPasswordDialog({
    required String title,
    required String message,
  }) async {
    final passwordController = TextEditingController();

    return await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.lock_outline, color: Colors.orange),
            const SizedBox(width: 12),
            Text(title),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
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
              onSubmitted: (value) => Navigator.of(context).pop(value),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(passwordController.text),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('تأكيد'),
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

  /// ✅ استعادة نسخة احتياطية (نفس السلوك السابق بالحرف)
  Future<void> _restoreBackup(BackupInfo backup) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('استعادة النسخة الاحتياطية'),
        content: Text('هل تريد استعادة ${backup.fileName}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('استعادة'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final result = await widget.backupService.restoreBackup(backup.path);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success ? Colors.green : Colors.red,
      ),
    );

    // Show restart alert if restore was successful
    if (result.success) {
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('إعادة تشغيل مطلوبة'),
          content: const Text(
            'تم استعادة النسخة الاحتياطية بنجاح.\n\n'
            'يرجى إعادة تشغيل التطبيق الآن لإتمام عملية الاستعادة.',
          ),
          icon: const Icon(
            Icons.restart_alt,
            size: 48,
            color: Colors.orange,
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
              },
              child: const Text('حسناً'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = UserRole.fromString(widget.currentUser.role);
    final canManageBackup = widget.authService.hasPermission(
      widget.currentUser,
      Permission.manageBackup,
    );

    return Scaffold(
      appBar: AppBar(
        title: const AppPageTitle(
          title: 'الإعدادات',
          subtitle: 'بيانات المتجر، النسخ الاحتياطي، وإدارة البيانات',
        ),
      ),
      body: ListView(
      padding: const EdgeInsets.all(AppSpace.xl),
      children: [

        // User info card
        Card(
          child: ListTile(
            leading: const Icon(Icons.account_circle, size: 40),
            title: Text(widget.currentUser.fullName),
            subtitle: Text(
              '${role.displayName} • @${widget.currentUser.username}',
            ),
            trailing: widget.currentUser.lastLogin != null
                ? Text(
                    'آخر دخول: ${DateFormat('yyyy-MM-dd HH:mm').format(widget.currentUser.lastLogin!)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  )
                : null,
          ),
        ),

        const SizedBox(height: 24),

        // Management section
        Text(
          'الإدارة',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),

        Card(
          child: ListTile(
            leading: const Icon(Icons.receipt_long),
            title: const Text('إعدادات الفاتورة'),
            subtitle: const Text('تعديل معلومات المتجر والضريبة'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const InvoiceSettingsPage(),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 24),

        // Backup section
        if (canManageBackup) ...[
          Text(
            'النسخ الاحتياطية',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),

          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.backup),
                  title: const Text('إنشاء نسخة احتياطية'),
                  subtitle: const Text('حفظ جميع البيانات في مكان تختاره'),
                  trailing: _isLoadingBackups
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : null,
                  onTap: _isLoadingBackups ? null : _createBackup,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.file_download),
                  title: const Text('استيراد نسخة احتياطية'),
                  subtitle: const Text('استعادة من ملف خارجي'),
                  onTap: _importBackup,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Available backups — صف واحد مطوي، ولما يتفتح تبان النسخ كليستة
          if (_backups.isNotEmpty)
            Card(
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                leading: const Icon(Icons.folder_copy_outlined, color: AppPalette.brand),
                title: Text(
                  'النسخ الاحتياطية (${_backups.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                subtitle: Text(
                  'اضغط لعرض النسخ المتاحة',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                children: [
                  const Divider(height: 1),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 340),
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: _backups.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final backup = _backups[index];
                        return ListTile(
                          leading: const Icon(Icons.folder_zip, color: AppPalette.brand),
                          title: Text(backup.fileName),
                          subtitle: Text(
                            '${backup.dateFormatted} • ${backup.sizeFormatted}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.restore),
                            tooltip: 'استعادة',
                            onPressed: () => _restoreBackup(backup),
                          ),
                          onTap: () => _restoreBackup(backup),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
        ],

        const SizedBox(height: 24),

        // Database info
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('معلومات قاعدة البيانات'),
              ),
              const Divider(height: 1),
              FutureBuilder<int>(
                future: widget.backupService.getDatabaseSize(),
                builder: (context, snapshot) {
                  final size = snapshot.data ?? 0;
                  final sizeMB = (size / (1024 * 1024)).toStringAsFixed(2);
                  return ListTile(
                    title: const Text('حجم قاعدة البيانات'),
                    trailing: Text('$sizeMB MB'),
                  );
                },
              ),
              ListTile(
                title: const Text('النوع'),
                trailing: const Text('SQLite (Drift)'),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Dangerous Operations
        if (canManageBackup) ...[
          Text(
            'عمليات خطيرة',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.red),
          ),
          const SizedBox(height: 12),

          Card(
            color: Colors.orange.shade50,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.delete_sweep, color: Colors.orange),
                  title: const Text(
                    'حذف البضاعة كلها',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: const Text('حذف جميع المنتجات من المخزون'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: _deleteAllItems,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.warning, color: Colors.red),
                  title: const Text(
                    'حذف كل شيء',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                  ),
                  subtitle: const Text('حذف جميع البيانات (المبيعات، المخزون، المصروفات، إلخ)'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.red),
                  onTap: _deleteEverything,
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 24),

        // Logout button
        Card(
          color: Colors.red.shade50,
          child: ListTile(
            leading: Icon(Icons.logout, color: Colors.red.shade700),
            title: Text(
              'تسجيل الخروج',
              style: TextStyle(
                color: Colors.red.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: const Text('الخروج من الحساب الحالي'),
            onTap: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('تسجيل الخروج'),
                  content: const Text('هل أنت متأكد من تسجيل الخروج؟'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('إلغاء'),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                      ),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('تسجيل الخروج'),
                    ),
                  ],
                ),
              );

              if (confirm == true && mounted) {
                await widget.authService.logout();
                if (widget.onLogout != null) {
                  widget.onLogout!();
                }
              }
            },
          ),
        ),

        const SizedBox(height: 24),
      ],
      ),
    );
  }
}
