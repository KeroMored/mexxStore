import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/app_database.dart';
import '../database/connection/connection_native.dart';

class BackupService {
  final AppDatabase database;

  BackupService(this.database);

  /// ✅ اسم ملف الإعدادات داخل النسخة الاحتياطية
  static const String _settingsFileName = 'settings.json';

  /// ✅ الإعدادات المحفوظة في SharedPreferences (خارج قاعدة البيانات)
  /// بدونها تفقد الاستعادة اسم المتجر والأرقام والضريبة وحالة التفعيل
  static const List<String> _stringSettings = [
    'store_name',
    'store_address',
    'store_phone',
    'activation_date',
  ];
  static const List<String> _stringListSettings = [
    'store_phones_additional',
  ];
  static const List<String> _doubleSettings = ['tax_rate'];
  static const List<String> _boolSettings = ['app_activated'];

  Future<Map<String, dynamic>> _readSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final data = <String, dynamic>{};

    for (final key in _stringSettings) {
      final value = prefs.getString(key);
      if (value != null) data[key] = value;
    }
    for (final key in _stringListSettings) {
      final value = prefs.getStringList(key);
      if (value != null) data[key] = value;
    }
    for (final key in _doubleSettings) {
      final value = prefs.getDouble(key);
      if (value != null) data[key] = value;
    }
    for (final key in _boolSettings) {
      final value = prefs.getBool(key);
      if (value != null) data[key] = value;
    }

    return data;
  }

  Future<void> _applySettings(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();

    for (final key in _stringSettings) {
      final value = data[key];
      if (value is String) await prefs.setString(key, value);
    }
    for (final key in _stringListSettings) {
      final value = data[key];
      if (value is List) {
        await prefs.setStringList(
          key,
          value.whereType<String>().toList(growable: false),
        );
      }
    }
    for (final key in _doubleSettings) {
      final value = data[key];
      if (value is num) await prefs.setDouble(key, value.toDouble());
    }
    for (final key in _boolSettings) {
      final value = data[key];
      if (value is bool) await prefs.setBool(key, value);
    }
  }

  Future<void> _deleteIfExists(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // تجاهل: ملف مؤقت غير موجود أو مقفول
    }
  }

  /// Create backup of database
  ///
  /// [prefix] هو أول اسم الملف. النسخة العادية `backup_`، والنسخة اللي
  /// بتتعمل أوتوماتيك قبل «حذف كل شيء» `pre_wipe_` عشان تبان في الليستة.
  Future<BackupResult> createBackup({String? customPath, String prefix = 'backup'}) async {
    try {
      // ✅ نستخدم نفس ملف قاعدة البيانات الذي يفتحه التطبيق (mexx.db)
      final dbFile = await getDatabaseFile();

      if (!await dbFile.exists()) {
        return BackupResult(
          success: false,
          message:
              'ملف قاعدة البيانات غير موجود. يرجى استخدام التطبيق أولاً لإنشاء بيانات.\nالمسار المتوقع: ${dbFile.path}',
        );
      }

      // ✅ تفريغ سجل WAL (إن كان مستخدماً) قبل النسخ حتى تكون النسخة متسقة
      try {
        await database.customStatement('PRAGMA wal_checkpoint(TRUNCATE);');
      } catch (_) {
        // ليست كل قواعد البيانات في وضع WAL، ولا مشكلة في ذلك
      }

      // Create backup filename with timestamp
      final timestamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(DateTime.now());
      final backupFileName = '${prefix}_$timestamp.zip';

      // Determine backup location
      Directory backupDir;
      if (customPath != null) {
        backupDir = Directory(customPath);
      } else {
        // Default: Create backups folder in documents
        final dbFolder = await getApplicationDocumentsDirectory();
        backupDir = Directory(p.join(dbFolder.path, 'backups'));
      }

      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }

      final backupPath = p.join(backupDir.path, backupFileName);

      // Create archive
      final encoder = ZipFileEncoder();
      encoder.create(backupPath);

      // Add database file (بالاسم الصحيح داخل الأرشيف)
      encoder.addFile(dbFile, kDatabaseFileName);

      // ✅ إضافة إعدادات التطبيق (اسم المتجر، الأرقام، الضريبة، التفعيل)
      final settingsFile = File(p.join(backupDir.path, 'backup_settings.tmp'));
      await settingsFile.writeAsString(jsonEncode(await _readSettings()));
      encoder.addFile(settingsFile, _settingsFileName);
      await _deleteIfExists(settingsFile);

      encoder.close();

      final backupFileSize = await File(backupPath).length();

      return BackupResult(
        success: true,
        message: 'تم إنشاء النسخة الاحتياطية بنجاح',
        backupPath: backupPath,
        backupSize: backupFileSize,
      );
    } catch (e) {
      return BackupResult(
        success: false,
        message: 'فشل إنشاء النسخة الاحتياطية: $e',
      );
    }
  }

  /// Restore backup from file
  ///
  /// خطوات آمنة: نفك الأرشيف إلى ملف مؤقت أولاً، ثم نغلق قاعدة البيانات،
  /// ثم نستبدل الملف (بعد أخذ نسخة من الحالة الحالية)، ثم نستعيد الإعدادات.
  /// بعدها يجب إعادة تشغيل التطبيق (شاشة الإعدادات تعرض هذا التنبيه).
  Future<BackupResult> restoreBackup(String backupPath) async {
    File? staging;

    try {
      final backupFile = File(backupPath);

      if (!await backupFile.exists()) {
        return BackupResult(
          success: false,
          message: 'ملف النسخة الاحتياطية غير موجود',
        );
      }

      // Extract backup
      final bytes = await backupFile.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);

      // ✅ ندعم النسخ القديمة أيضاً (كانت تحمل اسم store_management.db)
      final dbEntry = archive.findFile(kDatabaseFileName) ??
          archive.findFile('store_management.db');

      if (dbEntry == null) {
        return BackupResult(
          success: false,
          message: 'ملف قاعدة البيانات غير موجود في النسخة الاحتياطية',
        );
      }

      final dbFile = await getDatabaseFile();

      // ✅ 1) نفك قاعدة البيانات إلى ملف مؤقت قبل إغلاق التطبيق/القاعدة
      staging = File('${dbFile.path}.restore_tmp');
      await staging.writeAsBytes(dbEntry.content as List<int>, flush: true);

      // ✅ 2) نسخة أمان من قاعدة البيانات الحالية قبل الاستبدال
      if (await dbFile.exists()) {
        await dbFile.copy('${dbFile.path}.before_restore');
      }

      // ✅ 3) إغلاق قاعدة البيانات قبل استبدال الملف (Drift/sqlite)
      await database.close();

      // ✅ 4) حذف ملفات WAL/SHM القديمة حتى لا تُقرأ مع القاعدة الجديدة
      await _deleteIfExists(File('${dbFile.path}-wal'));
      await _deleteIfExists(File('${dbFile.path}-shm'));

      // ✅ 5) استبدال الملف
      await staging.copy(dbFile.path);
      await _deleteIfExists(staging);

      // ✅ 6) استعادة الإعدادات إن كانت النسخة تحتوي عليها
      final settingsEntry = archive.findFile(_settingsFileName);
      if (settingsEntry != null) {
        try {
          final decoded = jsonDecode(utf8.decode(settingsEntry.content as List<int>));
          if (decoded is Map<String, dynamic>) {
            await _applySettings(decoded);
          }
        } catch (_) {
          // الإعدادات تالفة: القاعدة استُعيدت، ونكمل بدون إعدادات
        }
      }

      return BackupResult(
        success: true,
        message: 'تم استعادة النسخة الاحتياطية بنجاح',
        backupPath: backupPath,
        restartRequired: true,
      );
    } catch (e) {
      // تنظيف الملف المؤقت في حال الفشل
      if (staging != null) await _deleteIfExists(staging);

      return BackupResult(
        success: false,
        message: 'فشل استعادة النسخة الاحتياطية: $e',
      );
    }
  }

  /// Get list of available backups
  Future<List<BackupInfo>> getAvailableBackups() async {
    try {
      final dbFolder = await getApplicationDocumentsDirectory();
      final backupDir = Directory(p.join(dbFolder.path, 'backups'));

      if (!await backupDir.exists()) {
        return [];
      }

      final backups = <BackupInfo>[];

      await for (final entity in backupDir.list()) {
        if (entity is File && entity.path.endsWith('.zip')) {
          final stat = await entity.stat();
          final fileName = p.basename(entity.path);

          backups.add(BackupInfo(
            fileName: fileName,
            path: entity.path,
            size: stat.size,
            createdAt: stat.modified,
          ));
        }
      }

      // Sort by date (newest first)
      backups.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return backups;
    } catch (e) {
      return [];
    }
  }

  /// Delete old backups (keep only last N backups)
  Future<void> cleanOldBackups({int keepLast = 10}) async {
    try {
      final backups = await getAvailableBackups();

      if (backups.length <= keepLast) return;

      // Delete old backups
      for (int i = keepLast; i < backups.length; i++) {
        final file = File(backups[i].path);
        if (await file.exists()) {
          await file.delete();
        }
      }
    } catch (e) {
      // Silent fail
    }
  }

  /// Auto backup (call this daily)
  Future<BackupResult> autoBackup() async {
    final result = await createBackup();

    if (result.success) {
      // Clean old backups
      await cleanOldBackups(keepLast: 30); // Keep last 30 days
    }

    return result;
  }

  /// Export backup to user-selected location
  Future<BackupResult> exportBackup() async {
    try {
      // Create backup first
      final backupResult = await createBackup();

      if (!backupResult.success) {
        return backupResult;
      }

      // Let user choose save location
      final outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'حفظ النسخة الاحتياطية',
        fileName: p.basename(backupResult.backupPath!),
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );

      if (outputPath == null) {
        return BackupResult(
          success: false,
          message: 'تم إلغاء العملية',
        );
      }

      // Copy backup to selected location
      final backupFile = File(backupResult.backupPath!);
      await backupFile.copy(outputPath);

      return BackupResult(
        success: true,
        message: 'تم تصدير النسخة الاحتياطية بنجاح',
        backupPath: outputPath,
      );
    } catch (e) {
      return BackupResult(
        success: false,
        message: 'فشل تصدير النسخة الاحتياطية: $e',
      );
    }
  }

  /// Import backup from user-selected file
  Future<BackupResult> importBackup() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        dialogTitle: 'اختر ملف النسخة الاحتياطية',
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );

      if (result == null || result.files.isEmpty) {
        return BackupResult(
          success: false,
          message: 'لم يتم اختيار ملف',
        );
      }

      final filePath = result.files.first.path!;
      return await restoreBackup(filePath);
    } catch (e) {
      return BackupResult(
        success: false,
        message: 'فشل استيراد النسخة الاحتياطية: $e',
      );
    }
  }

  /// Get database file size
  Future<int> getDatabaseSize() async {
    try {
      final dbFile = await getDatabaseFile();

      if (!await dbFile.exists()) return 0;

      final stat = await dbFile.stat();
      return stat.size;
    } catch (e) {
      return 0;
    }
  }
}

// ==================== BACKUP RESULT ====================
class BackupResult {
  final bool success;
  final String message;
  final String? backupPath;
  final int? backupSize;
  final bool restartRequired;

  BackupResult({
    required this.success,
    required this.message,
    this.backupPath,
    this.backupSize,
    this.restartRequired = false,
  });
}

// ==================== BACKUP INFO ====================
class BackupInfo {
  final String fileName;
  final String path;
  final int size;
  final DateTime createdAt;

  BackupInfo({
    required this.fileName,
    required this.path,
    required this.size,
    required this.createdAt,
  });

  String get sizeFormatted {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String get dateFormatted {
    return DateFormat('yyyy-MM-dd HH:mm').format(createdAt);
  }
}
