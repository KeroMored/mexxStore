import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

/// ✅ اسم ملف قاعدة البيانات في مكان واحد
/// يُستخدم في الاتصال وفي النسخ الاحتياطي حتى لا يختلف الاسم بينهما
const String kDatabaseFileName = 'mexx.db';

/// ✅ ملف قاعدة البيانات الذي يفتحه التطبيق فعلياً (مجلد المستندات)
Future<File> getDatabaseFile() async {
  final dbFolder = await getApplicationDocumentsDirectory();
  return File(p.join(dbFolder.path, kDatabaseFileName));
}

DatabaseConnection connect() {
  return DatabaseConnection.delayed(Future(() async {
    final file = await getDatabaseFile();
    return DatabaseConnection(NativeDatabase(file));
  }));
}
