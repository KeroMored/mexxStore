/// ✅ Validation Helper for preventing integer overflow and invalid quantities
/// 
/// This class provides safe math operations and validation to prevent:
/// - Integer overflow in quantity calculations
/// - Negative stock quantities
/// - Unrealistic large numbers

class ValidationHelper {
  // ==================== CONSTANTS ====================
  
  /// Maximum allowed quantity for any single operation
  /// This prevents integer overflow when multiplied by bundle quantities
  static const int MAX_QUANTITY = 99999;
  
  /// Maximum allowed stock quantity in database
  /// SQLite INTEGER is 64-bit, but we use a safe limit
  static const int MAX_STOCK_QUANTITY = 999999999; // ~1 billion
  
  /// Minimum allowed quantity (always 0, never negative in display)
  static const int MIN_QUANTITY = 0;
  
  /// Maximum bundle quantity (items per bundle/offer)
  static const int MAX_BUNDLE_QTY = 1000;

  // ==================== VALIDATION METHODS ====================
  
  /// Validate input quantity (from user input fields)
  /// Returns error message if invalid, null if valid
  static String? validateInputQuantity(int? qty) {
    if (qty == null) {
      return 'الكمية مطلوبة';
    }
    
    if (qty < 0) {
      return 'الكمية لا يمكن أن تكون سالبة';
    }
    
    if (qty == 0) {
      return 'الكمية يجب أن تكون أكبر من صفر';
    }
    
    if (qty > MAX_QUANTITY) {
      return 'الحد الأقصى للكمية هو $MAX_QUANTITY';
    }
    
    return null; // Valid
  }
  
  /// Validate stock quantity (in database)
  /// Returns error message if invalid, null if valid
  static String? validateStockQuantity(int qty) {
    if (qty < 0) {
      return 'المخزون لا يمكن أن يكون سالباً';
    }
    
    if (qty > MAX_STOCK_QUANTITY) {
      return 'المخزون تجاوز الحد الأقصى المسموح';
    }
    
    return null; // Valid
  }
  
  /// Validate bundle quantity
  static String? validateBundleQuantity(int? bundleQty) {
    if (bundleQty == null) return null; // Nullable is ok (means no bundle)
    
    if (bundleQty < 1) {
      return 'عدد القطع يجب أن يكون 1 أو أكثر';
    }
    
    if (bundleQty > MAX_BUNDLE_QTY) {
      return 'الحد الأقصى للقطع في العرض هو $MAX_BUNDLE_QTY';
    }
    
    return null; // Valid
  }

  // ==================== SAFE MATH OPERATIONS ====================
  
  /// Safe multiplication for quantity calculations
  /// Returns null if overflow would occur
  static int? safeMultiply(int a, int b) {
    // Check if multiplication would overflow
    if (a == 0 || b == 0) return 0;
    
    // Check if result would exceed MAX_STOCK_QUANTITY
    if (a > MAX_STOCK_QUANTITY ~/ b) {
      return null; // Would overflow
    }
    
    final result = a * b;
    
    // Double-check result
    if (result > MAX_STOCK_QUANTITY || result < 0) {
      return null; // Overflow detected
    }
    
    return result;
  }
  
  /// Safe addition for stock updates
  /// Returns null if overflow would occur
  static int? safeAdd(int a, int b) {
    final result = a + b;
    
    // Check for overflow
    if (result < 0 || result > MAX_STOCK_QUANTITY) {
      return null; // Overflow
    }
    
    return result;
  }
  
  /// Safe subtraction for stock updates
  /// Returns null if would result in negative (insufficient stock)
  static int? safeSubtract(int a, int b) {
    final result = a - b;
    
    // Check for negative result
    if (result < 0) {
      return null; // Insufficient stock
    }
    
    return result;
  }
  
  /// Calculate actual quantity for bundles safely
  /// qty: number of bundles
  /// bundleQty: items per bundle
  /// Returns actual item count, or null if overflow
  static int? calculateActualQuantity(int qty, int bundleQty) {
    // Validate inputs first
    if (validateInputQuantity(qty) != null) return null;
    if (validateBundleQuantity(bundleQty) != null) return null;
    
    // Safe multiply
    return safeMultiply(qty, bundleQty);
  }

  // ==================== USER-FRIENDLY ERROR MESSAGES ====================
  
  /// Get user-friendly error message for overflow
  static String getOverflowErrorMessage(String operation) {
    switch (operation) {
      case 'add':
        return '⚠️ خطأ: الكمية كبيرة جداً!\nلا يمكن إضافة هذه الكمية للمخزون';
      case 'subtract':
        return '⚠️ خطأ: المخزون غير كافي!\nالكمية المطلوبة أكبر من المتوفر';
      case 'multiply':
        return '⚠️ خطأ: الكمية كبيرة جداً!\nتأكد من الكمية وعدد القطع في العرض';
      case 'invalid_qty':
        return '⚠️ خطأ: الكمية غير صحيحة!\nالكمية يجب أن تكون بين 1 و $MAX_QUANTITY';
      default:
        return '⚠️ خطأ: قيمة غير صحيحة!';
    }
  }
  
  /// Check if a quantity looks like an overflow error (unrealistic number)
  static bool isOverflowNumber(int qty) {
    // Numbers larger than MAX_STOCK_QUANTITY are definitely overflow
    if (qty > MAX_STOCK_QUANTITY) return true;
    
    // Negative numbers close to int min are overflow
    if (qty < -MAX_STOCK_QUANTITY) return true;
    
    return false;
  }
  
  /// Sanitize a potentially corrupted quantity
  /// If overflow detected, return 0
  static int sanitizeQuantity(int qty) {
    if (isOverflowNumber(qty)) {
      return 0; // Reset to 0 if corrupted
    }
    
    // Clamp to valid range
    if (qty < 0) return 0;
    if (qty > MAX_STOCK_QUANTITY) return MAX_STOCK_QUANTITY;
    
    return qty;
  }
  
  /// ✅ CRITICAL: Validate before ANY database write
  /// This MUST be called before insertItem or updateItem
  /// Returns error message if invalid, null if valid
  static String? validateBeforeDbWrite(int stockQty, int? bundleQty) {
    // Check stock quantity
    final stockError = validateStockQuantity(stockQty);
    if (stockError != null) {
      return 'خطأ في المخزون: $stockError';
    }
    
    // Check for suspicious overflow values
    if (isOverflowNumber(stockQty)) {
      return '⚠️ خطأ خطير: تم اكتشاف رقم غير صحيح ($stockQty)!\nالعملية ملغية لحماية البيانات.';
    }
    
    // Check bundle quantity if provided
    if (bundleQty != null) {
      final bundleError = validateBundleQuantity(bundleQty);
      if (bundleError != null) {
        return 'خطأ في العرض: $bundleError';
      }
      
      if (isOverflowNumber(bundleQty)) {
        return '⚠️ خطأ خطير: عدد القطع في العرض غير صحيح ($bundleQty)!\nالعملية ملغية.';
      }
    }
    
    return null; // ✅ All validations passed
  }

  // ==================== FORMATTING ====================
  
  /// Format quantity for display (with thousand separators)
  static String formatQuantity(int qty) {
    // Check for overflow first
    if (isOverflowNumber(qty)) {
      return '⚠️ خطأ';
    }
    
    return qty.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
  }
  
  // ==================== BARCODE GENERATION ====================
  
  /// Generate automatic 5-6 digit barcode for new items
  /// Format: 10001, 10002, 10003, etc.
  /// - Short and simple (5-6 digits only)
  /// - Easy to type manually if scanner fails
  /// - Unique based on item count
  static String generateBarcode(int itemCount) {
    // Start from 10001 (5 digits) and increment
    return (10000 + itemCount + 1).toString();
  }
  
  /// Validate barcode format
  /// Returns true if barcode is valid
  static bool isValidBarcode(String? barcode) {
    if (barcode == null || barcode.isEmpty) {
      return false;
    }
    
    // Must be numeric only
    if (!RegExp(r'^\d+$').hasMatch(barcode)) {
      return false;
    }
    
    // Length between 4 and 20 digits (reasonable range)
    if (barcode.length < 4 || barcode.length > 20) {
      return false;
    }
    
    return true;
  }
}
