import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import '../database/app_database.dart';

class BackupService {
  final AppDatabase database;

  BackupService(this.database);

  /// Create backup of database
  Future<BackupResult> createBackup({String? customPath}) async {
    try {
      // Get database file
      final dbFolder = await getApplicationDocumentsDirectory();
      final dbFile = File(p.join(dbFolder.path, 'store_management.db'));

      if (!await dbFile.exists()) {
        return BackupResult(
          success: false,
          message: 'ملف قاعدة البيانات غير موجود. يرجى استخدام التطبيق أولاً لإنشاء بيانات.\nالمسار المتوقع: ${dbFile.path}',
        );
      }

      // Create backup filename with timestamp
      final timestamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(DateTime.now());
      final backupFileName = 'backup_$timestamp.zip';

      // Determine backup location
      Directory backupDir;
      if (customPath != null) {
        backupDir = Directory(customPath);
      } else {
        // Default: Create backups folder in documents
        backupDir = Directory(p.join(dbFolder.path, 'backups'));
      }

      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }

      final backupPath = p.join(backupDir.path, backupFileName);

      // Create archive
      final encoder = ZipFileEncoder();
      encoder.create(backupPath);
      
      // Add database file
      encoder.addFile(dbFile);
      
      // Add timestamp info file
      final infoFile = File(p.join(dbFolder.path, 'backup_info.txt'));
      await infoFile.writeAsString(
        'Backup created: ${DateTime.now()}\n'
        'Database: store_management.db\n'
      );
      encoder.addFile(infoFile);
      await infoFile.delete();
      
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
  Future<BackupResult> restoreBackup(String backupPath) async {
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

      // Find database file in archive
      final dbEntry = archive.findFile('store_management.db');

      if (dbEntry == null) {
        return BackupResult(
          success: false,
          message: 'ملف قاعدة البيانات غير موجود في النسخة الاحتياطية',
        );
      }

      // Get database location
      final dbFolder = await getApplicationDocumentsDirectory();
      final dbFile = File(p.join(dbFolder.path, 'store_management.db'));

      // Create backup of current database before restoring
      if (await dbFile.exists()) {
        final backupCurrent = File(p.join(
          dbFolder.path,
          'store_management_before_restore.db',
        ));
        await dbFile.copy(backupCurrent.path);
      }

      // Write restored database
      await File(dbFile.path).writeAsBytes(dbEntry.content as List<int>);

      return BackupResult(
        success: true,
        message: 'تم استعادة النسخة الاحتياطية بنجاح',
      );
    } catch (e) {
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
      final dbFolder = await getApplicationDocumentsDirectory();
      final dbFile = File(p.join(dbFolder.path, 'store_management.db'));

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

  BackupResult({
    required this.success,
    required this.message,
    this.backupPath,
    this.backupSize,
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
