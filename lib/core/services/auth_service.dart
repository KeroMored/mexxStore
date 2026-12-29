import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drift/drift.dart';
import '../database/app_database.dart';

class AuthService {
  final AppDatabase _db;
  static const String _currentUserKey = 'current_user_id';

  AuthService(this._db);

  /// Hash password using SHA-256
  String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Login user
  Future<AuthResult> login(String username, String password) async {
    try {
      final user = await _db.getUserByUsername(username);

      if (user == null) {
        return AuthResult(success: false, message: 'اسم المستخدم غير موجود');
      }

      if (!user.isActive) {
        return AuthResult(success: false, message: 'هذا الحساب معطل');
      }

      final hashedPassword = _hashPassword(password);

      if (user.passwordHash != hashedPassword) {
        return AuthResult(success: false, message: 'كلمة المرور غير صحيحة');
      }

      // Update last login
      await _db.updateUser(
        UsersCompanion.insert(
          id: Value(user.id),
          username: user.username,
          passwordHash: user.passwordHash,
          fullName: user.fullName,
          role: user.role,
          lastLogin: Value(DateTime.now()),
        ),
      );

      // Save current user ID
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_currentUserKey, user.id);

      return AuthResult(success: true, user: user);
    } catch (e) {
      return AuthResult(success: false, message: 'حدث خطأ: $e');
    }
  }

  /// Logout user
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_currentUserKey);
  }

  /// Get current logged in user
  Future<User?> getCurrentUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt(_currentUserKey);

      if (userId == null) return null;

      return await _db.getUserById(userId);
    } catch (e) {
      return null;
    }
  }

  /// Check if user is logged in
  Future<bool> isLoggedIn() async {
    final user = await getCurrentUser();
    return user != null && user.isActive;
  }

  /// Create new user (admin only)
  Future<AuthResult> createUser({
    required String username,
    required String password,
    required String fullName,
    required UserRole role,
  }) async {
    try {
      // Check if username already exists
      final existingUser = await _db.getUserByUsername(username);
      if (existingUser != null) {
        return AuthResult(
          success: false,
          message: 'اسم المستخدم موجود بالفعل',
        );
      }

      final hashedPassword = _hashPassword(password);

      final userId = await _db.insertUser(
        UsersCompanion.insert(
          username: username,
          passwordHash: hashedPassword,
          fullName: fullName,
          role: role.name,
        ),
      );

      final user = await _db.getUserById(userId);

      return AuthResult(success: true, user: user);
    } catch (e) {
      return AuthResult(success: false, message: 'فشل إنشاء المستخدم: $e');
    }
  }

  /// Change password
  Future<AuthResult> changePassword({
    required int userId,
    required String oldPassword,
    required String newPassword,
  }) async {
    try {
      final user = await _db.getUserById(userId);

      if (user == null) {
        return AuthResult(success: false, message: 'المستخدم غير موجود');
      }

      final oldHashedPassword = _hashPassword(oldPassword);

      if (user.passwordHash != oldHashedPassword) {
        return AuthResult(success: false, message: 'كلمة المرور القديمة غير صحيحة');
      }

      final newHashedPassword = _hashPassword(newPassword);

      await _db.updateUser(
        UsersCompanion.insert(
          id: Value(user.id),
          username: user.username,
          passwordHash: newHashedPassword,
          fullName: user.fullName,
          role: user.role,
        ),
      );

      return AuthResult(success: true, message: 'تم تغيير كلمة المرور بنجاح');
    } catch (e) {
      return AuthResult(success: false, message: 'فشل تغيير كلمة المرور: $e');
    }
  }

  /// Check if user has permission
  bool hasPermission(User user, Permission permission) {
    final role = UserRole.fromString(user.role);
    return role.permissions.contains(permission);
  }
}

// ==================== AUTH RESULT ====================
class AuthResult {
  final bool success;
  final String? message;
  final User? user;

  AuthResult({
    required this.success,
    this.message,
    this.user,
  });
}

// ==================== USER ROLES ====================
enum UserRole {
  admin,
  manager,
  cashier;

  static UserRole fromString(String role) {
    return UserRole.values.firstWhere(
      (r) => r.name == role,
      orElse: () => UserRole.cashier,
    );
  }

  List<Permission> get permissions {
    switch (this) {
      case UserRole.admin:
        return Permission.values; // All permissions
      case UserRole.manager:
        return [
          Permission.viewInventory,
          Permission.addItem,
          Permission.editItem,
          Permission.viewSales,
          Permission.makeSale,
          Permission.viewReturns,
          Permission.processReturn,
          Permission.viewReports,
          Permission.viewAuditLog,
        ];
      case UserRole.cashier:
        return [
          Permission.viewInventory,
          Permission.viewSales,
          Permission.makeSale,
          Permission.processReturn,
        ];
    }
  }

  String get displayName {
    switch (this) {
      case UserRole.admin:
        return 'مدير النظام';
      case UserRole.manager:
        return 'مدير';
      case UserRole.cashier:
        return 'كاشير';
    }
  }
}

// ==================== PERMISSIONS ====================
enum Permission {
  // Inventory
  viewInventory,
  addItem,
  editItem,
  deleteItem,

  // Sales
  viewSales,
  makeSale,
  deleteSale,

  // Returns
  viewReturns,
  processReturn,

  // Reports
  viewReports,
  exportReports,

  // Users
  viewUsers,
  createUser,
  editUser,
  deleteUser,

  // System
  viewAuditLog,
  manageBackup,
}
