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

  /// ✅ ملف بيان داخل النسخة: إصدار القاعدة وعدد صفوف كل جدول ومفاتيح
  /// الإعدادات، عشان يبان بالظبط إيه اللي جوه النسخة.
  static const String _manifestFileName = 'manifest.json';

  /// ✅ مفتاح بيقول إن الإعدادات دي كاملة (كل مفاتيح التطبيق).
  /// النسخ القديمة ماكانتش كده، وكانت بتحتوي على مفاتيح محددة بس.
  static const String _completeKey = '_complete';

  /// ✅ نقرأ كل مفاتيح الإعدادات المحفوظة في SharedPreferences، من غير
  /// قائمة ثابتة، عشان أي إعداد جديد يدخل النسخة تلقائياً.
  Future<Map<String, dynamic>> _readSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final data = <String, dynamic>{};

    for (final key in prefs.getKeys()) {
      final value = prefs.get(key);
      if (value is String || value is bool || value is int || value is double) {
        data[key] = value;
      } else if (value is List) {
        data[key] = value.map((e) => e.toString()).toList(growable: false);
      }
    }

    return data;
  }

  /// ✅ استعادة الإعدادات: بتتعامل مع النسخ الجديدة (كل المفاتيح) والقديمة
  /// (مفاتيح محددة) بنفس الطريقة، وبتشيل أي مفتاح مش موجود في النسخة لو
  /// النسخة معلّمة إنها كاملة.
  Future<void> _applySettings(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();

    final isComplete = data[_completeKey] == true;
    final values = data['values'];

    final Map<String, dynamic> actual = values is Map
        ? values.map((key, value) => MapEntry(key.toString(), value))
        : (Map<String, dynamic>.from(data)..remove(_completeKey));

    if (isComplete) {
      for (final key in prefs.getKeys().toList()) {
        if (!actual.containsKey(key)) await prefs.remove(key);
      }
    }

    for (final entry in actual.entries) {
      final value = entry.value;
      if (value is String) {
        await prefs.setString(entry.key, value);
      } else if (value is bool) {
        await prefs.setBool(entry.key, value);
      } else if (value is int) {
        await prefs.setInt(entry.key, value);
      } else if (value is double) {
        await prefs.setDouble(entry.key, value);
      } else if (value is num) {
        await prefs.setDouble(entry.key, value.toDouble());
      } else if (value is List) {
        await prefs.setStringList(
          entry.key,
          value.map((e) => e.toString()).toList(growable: false),
        );
      }
    }
  }

  /// ✅ بيان النسخة: إصدار القاعدة + عدد صفوف كل جدول + مفاتيح الإعدادات.
  /// الفايدة إنه يثبت إن كل الجداول موجودة، وأي جدول جديد يظهر فيه تلقائياً.
  Future<Map<String, dynamic>> _buildManifest(List<String> settingsKeys) async {
    final tables = <String, int>{};

    for (final table in database.allTables) {
      try {
        final row = await database
            .customSelect('SELECT COUNT(*) AS c FROM "${table.actualTableName}"')
            .getSingle();
        tables[table.actualTableName] = (row.data['c'] as int?) ?? 0;
      } catch (_) {
        tables[table.actualTableName] = -1;
      }
    }

    return {
      'app': 'mexxStore',
      'schema_version': database.schemaVersion,
      'created_at': DateTime.now().toIso8601String(),
      'database_file': kDatabaseFileName,
      'tables': tables,
      'settings_keys': settingsKeys,
    };
  }

  /// ✅ لقطة متسقة من قاعدة البيانات.
  /// `VACUUM INTO` بتكتب ملف واحد كامل فيه كل حاجة (حتى اللي لسه في WAL)،
  /// فمفيش خطر إن صفوف جديدة تفضل بره النسخة. لو مش متاحة، بنعمل
  /// checkpoint وننسخ الملف زي الأول.
  Future<File> _snapshotDatabase(File dbFile) async {
    final snapshot = File('${dbFile.path}.backup_tmp');
    await _deleteIfExists(snapshot);

    try {
      final escapedPath = snapshot.path.replaceAll("'", "''");
      await database.customStatement("VACUUM INTO '$escapedPath'");
      if (await snapshot.exists() && await snapshot.length() > 0) {
        return snapshot;
      }
    } catch (_) {
      // نكمل بالطريقة الاحتياطية تحت
    }

    try {
      await database.customStatement('PRAGMA wal_checkpoint(TRUNCATE);');
    } catch (_) {
      // ليست كل قواعد البيانات في وضع WAL، ولا مشكلة في ذلك
    }

    await dbFile.copy(snapshot.path);
    return snapshot;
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

      // ✅ لقطة كاملة ومتسقة من قاعدة البيانات (كل الجداول: الموردين،
      //    الصادر والوارد، الألوان والمقاسات، السجل… إلخ)
      final snapshot = await _snapshotDatabase(dbFile);

      // ✅ كل إعدادات التطبيق من SharedPreferences (مش قائمة ثابتة)
      final settings = await _readSettings();

      // ✅ بيان بيوضح كل جدول وعدد صفوفه ومفاتيح الإعدادات
      final manifest = await _buildManifest(settings.keys.toList()..sort());

      // Create archive
      final encoder = ZipFileEncoder();
      encoder.create(backupPath);

      try {
        // Add database snapshot (بالاسم الصحيح داخل الأرشيف)
        encoder.addFile(snapshot, kDatabaseFileName);

        final settingsFile = File(p.join(backupDir.path, 'backup_settings.tmp'));
        await settingsFile.writeAsString(jsonEncode({
          _completeKey: true,
          'values': settings,
        }));
        encoder.addFile(settingsFile, _settingsFileName);
        await _deleteIfExists(settingsFile);

        final manifestFile = File(p.join(backupDir.path, 'backup_manifest.tmp'));
        await manifestFile.writeAsString(jsonEncode(manifest));
        encoder.addFile(manifestFile, _manifestFileName);
        await _deleteIfExists(manifestFile);
      } finally {
        encoder.close();
        await _deleteIfExists(snapshot);
      }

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
