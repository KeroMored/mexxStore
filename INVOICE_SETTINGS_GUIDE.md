# Invoice Settings Page - Implementation Guide

## Overview
The Invoice Settings page has been successfully implemented for the supermarket POS system. This page allows users to configure store information and tax settings that will be used on printed invoices.

## Navigation Path
```
BottomNavigationBar → Settings → إعدادات الفاتورة (Invoice Settings)
```

## Implementation Details

### 1. Files Modified/Created

#### Created:
- `lib/features/settings/presentation/screens/invoice_settings_page.dart` - Main invoice settings page

#### Modified:
- `lib/features/settings/presentation/screens/settings_screen.dart` - Added navigation button

### 2. Features Implemented

#### 2.1 Store Information Fields
- **Store Name (اسم المتجر)** - Required field
  - Validation: Cannot be empty
  - Icon: Icons.store
  - SharedPreferences key: `store_name`

- **Store Address (عنوان المتجر)** - Optional field
  - Multi-line input (2 lines)
  - Icon: Icons.location_on
  - SharedPreferences key: `store_address`

- **Primary Phone Number (رقم الهاتف الأساسي)** - Optional field
  - Phone keyboard type
  - Icon: Icons.phone
  - SharedPreferences key: `store_phone`

#### 2.2 Additional Phone Numbers
- Dynamic list of phone number fields
- Add button: "إضافة رقم هاتف آخر"
- Each field can be removed individually
- All additional phones saved to: `store_phones_additional` (StringList)
- Empty fields are automatically filtered out when saving

#### 2.3 Tax Rate Field
- **Tax Rate (نسبة الضريبة)** - Required field
  - Validation: Must be between 0-100
  - Decimal input allowed (up to 2 decimal places)
  - Icon: Icons.percent
  - Suffix: '%'
  - Helper text: "مثال: 14 للضريبة 14%"
  - Description: "أدخل نسبة الضريبة المطلوبة (اتركها 0 لعدم إضافة ضريبة)"
  - SharedPreferences key: `tax_rate` (Double)
  - Default: 0.0

### 3. Data Persistence

All settings are stored using `SharedPreferences`:

```dart
// Saving
final prefs = await SharedPreferences.getInstance();
await prefs.setString('store_name', storeName);
await prefs.setString('store_address', storeAddress);
await prefs.setString('store_phone', primaryPhone);
await prefs.setDouble('tax_rate', taxRate);
await prefs.setStringList('store_phones_additional', additionalPhones);

// Loading
final storeName = prefs.getString('store_name') ?? '';
final storeAddress = prefs.getString('store_address') ?? '';
final storePhone = prefs.getString('store_phone') ?? '';
final taxRate = prefs.getDouble('tax_rate') ?? 0.0;
final additionalPhones = prefs.getStringList('store_phones_additional') ?? [];
```

### 4. UI/UX Features

#### Theme Support
- Automatically adapts to light/dark theme
- Background color: Grey[100] in light mode, default in dark mode

#### Form Validation
- Store name is required
- Tax rate must be between 0-100
- Tax rate must be a valid number
- Form validates before saving

#### Loading States
- Initial loading indicator while fetching settings
- Save button shows loading spinner during save operation
- Button disabled during save to prevent duplicate submissions

#### User Feedback
- Success message: "تم حفظ الإعدادات بنجاح" (green)
- Error messages shown with red background
- All messages use SnackBar for consistency

### 5. Code Quality

#### State Management
- Proper disposal of all TextEditingControllers
- Controllers for dynamic fields managed in a list
- Loading and saving states managed with boolean flags

#### Validation
- Form-level validation with `GlobalKey<FormState>`
- Individual field validators
- Input formatters for decimal numbers (tax rate)

#### Best Practices
- Proper async/await handling
- Mounted checks before showing SnackBars
- Try-catch blocks for error handling
- Input formatters to restrict invalid input

### 6. Usage Example

```dart
// Navigate to Invoice Settings
Navigator.push(
  context,
  MaterialPageRoute(
    builder: (context) => const InvoiceSettingsPage(),
  ),
);

// Access saved settings later
final prefs = await SharedPreferences.getInstance();
final storeName = prefs.getString('store_name') ?? 'اسم المتجر';
final taxRate = prefs.getDouble('tax_rate') ?? 0.0;
```

### 7. Integration with Invoice Printing

To use these settings in your invoice printing logic:

```dart
Future<Map<String, dynamic>> getInvoiceSettings() async {
  final prefs = await SharedPreferences.getInstance();
  
  return {
    'storeName': prefs.getString('store_name') ?? '',
    'storeAddress': prefs.getString('store_address') ?? '',
    'primaryPhone': prefs.getString('store_phone') ?? '',
    'additionalPhones': prefs.getStringList('store_phones_additional') ?? [],
    'taxRate': prefs.getDouble('tax_rate') ?? 0.0,
  };
}

// In your invoice generation
final settings = await getInvoiceSettings();
final subtotal = calculateSubtotal(items);
final taxAmount = subtotal * (settings['taxRate'] / 100);
final total = subtotal + taxAmount;
```

## Testing Checklist

- [✓] Navigate from Settings to Invoice Settings page
- [✓] All fields load correctly from SharedPreferences
- [✓] Store name validation (required field)
- [✓] Tax rate validation (0-100 range)
- [✓] Add multiple additional phone numbers
- [✓] Remove additional phone numbers
- [✓] Save all settings successfully
- [✓] Settings persist after app restart
- [✓] Theme adaptation (light/dark mode)
- [✓] Loading states display correctly
- [✓] Error messages display correctly
- [✓] Success messages display correctly

## Dependencies

```yaml
shared_preferences: ^2.2.2  # Already included in pubspec.yaml
```

## Notes

1. All text is in Arabic (RTL support)
2. No additional dependencies required
3. Settings are stored locally on device
4. Empty additional phone fields are filtered out before saving
5. Tax rate of 0.0 means no tax will be applied
6. All fields except store name are optional (but tax rate requires a numeric value)

## Future Enhancements (Optional)

Consider these potential improvements:
- Add logo upload functionality
- Add business registration number field
- Add email field for digital invoices
- Export/import settings functionality
- Multiple tax rate presets
- Currency selection
- Invoice template customization
