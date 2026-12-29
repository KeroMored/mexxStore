# Invoice Settings Page - Visual Structure

## Page Layout

```
┌─────────────────────────────────────────────┐
│  ← إعدادات الفاتورة                         │  AppBar
├─────────────────────────────────────────────┤
│                                             │
│  ┌───────────────────────────────────────┐ │
│  │ 🏪 اسم المتجر                        │ │  Required
│  │ أدخل اسم المتجر                      │ │
│  └───────────────────────────────────────┘ │
│                                             │
│  ┌───────────────────────────────────────┐ │
│  │ 📍 عنوان المتجر                      │ │  Optional
│  │ أدخل عنوان المتجر                    │ │  (2 lines)
│  │                                       │ │
│  └───────────────────────────────────────┘ │
│                                             │
│  ┌───────────────────────────────────────┐ │
│  │ 📞 رقم الهاتف الأساسي                │ │  Optional
│  │ أدخل رقم هاتف المتجر                 │ │
│  └───────────────────────────────────────┘ │
│                                             │
│  ╔═══════════════════════════════════════╗ │
│  ║ أرقام هواتف إضافية                   ║ │  Card Section
│  ╠═══════════════════════════════════════╣ │
│  ║                                       ║ │
│  ║ ┌────────────────────────────┬─────┐ ║ │
│  ║ │ 📞 رقم هاتف 1             │  🗑  │ ║ │  Dynamic
│  ║ └────────────────────────────┴─────┘ ║ │  Fields
│  ║                                       ║ │
│  ║ ┌────────────────────────────┬─────┐ ║ │
│  ║ │ 📞 رقم هاتف 2             │  🗑  │ ║ │
│  ║ └────────────────────────────┴─────┘ ║ │
│  ║                                       ║ │
│  ║ ┌───────────────────────────────────┐║ │
│  ║ │ ➕ إضافة رقم هاتف آخر            │║ │  Add Button
│  ║ └───────────────────────────────────┘║ │
│  ╚═══════════════════════════════════════╝ │
│                                             │
│  أدخل نسبة الضريبة المطلوبة               │  Description
│  (اتركها 0 لعدم إضافة ضريبة)              │
│                                             │
│  ┌───────────────────────────────────────┐ │
│  │ % نسبة الضريبة                  %    │ │  Required
│  │ 0.0                                   │ │  (0-100)
│  │ مثال: 14 للضريبة 14%                 │ │  Helper text
│  └───────────────────────────────────────┘ │
│                                             │
│                                             │
│  ┌───────────────────────────────────────┐ │
│  │         حفظ الإعدادات                 │ │  Save Button
│  └───────────────────────────────────────┘ │
│                                             │
└─────────────────────────────────────────────┘
```

## Field Details

### 1. Store Name (اسم المتجر)
```
Icon: 🏪 (Icons.store)
Type: Text
Required: Yes
Validation: Cannot be empty
Key: 'store_name'
```

### 2. Store Address (عنوان المتجر)
```
Icon: 📍 (Icons.location_on)
Type: Multi-line text (2 lines)
Required: No
Key: 'store_address'
```

### 3. Primary Phone (رقم الهاتف الأساسي)
```
Icon: 📞 (Icons.phone)
Type: Phone number
Required: No
Keyboard: Phone
Key: 'store_phone'
```

### 4. Additional Phones (أرقام هواتف إضافية)
```
Icon: 📞 (Icons.phone)
Type: Dynamic list of phone fields
Required: No
Keyboard: Phone
Key: 'store_phones_additional'
Actions:
  - ➕ Add: "إضافة رقم هاتف آخر"
  - 🗑️ Remove: Red icon button per field
```

### 5. Tax Rate (نسبة الضريبة)
```
Icon: % (Icons.percent)
Type: Decimal number
Required: Yes (but can be 0)
Range: 0 - 100
Suffix: '%'
Helper: "مثال: 14 للضريبة 14%"
Key: 'tax_rate'
```

## Navigation Flow

```
Main App
   └── BottomNavigationBar (Settings Tab)
       └── Settings Screen
           └── Management Section (الإدارة)
               ├── إدارة العملاء (Customers)
               └── إعدادات الفاتورة (Invoice Settings) ← Click Here
                   └── Invoice Settings Page
                       ├── Load from SharedPreferences
                       ├── Edit Fields
                       ├── Validate Form
                       └── Save to SharedPreferences
```

## States

### Loading State
```
┌─────────────────────────────────────┐
│  ← إعدادات الفاتورة                 │
├─────────────────────────────────────┤
│                                     │
│                                     │
│           ⟳ Loading...              │
│                                     │
│                                     │
└─────────────────────────────────────┘
```

### Saving State
```
┌───────────────────────────────────┐
│        ⟳ حفظ الإعدادات           │  Button disabled
└───────────────────────────────────┘
```

### Success State
```
┌───────────────────────────────────┐
│ ✓ تم حفظ الإعدادات بنجاح        │  Green SnackBar
└───────────────────────────────────┘
```

### Error State
```
┌───────────────────────────────────┐
│ ✗ خطأ في حفظ الإعدادات: ...     │  Red SnackBar
└───────────────────────────────────┘
```

## Validation Errors

### Store Name Empty
```
┌───────────────────────────────────┐
│ 🏪 اسم المتجر                    │
│                                   │
│ اسم المتجر مطلوب                 │  ← Error message
└───────────────────────────────────┘
```

### Tax Rate Invalid (>100)
```
┌───────────────────────────────────┐
│ % نسبة الضريبة              %   │
│ 150                               │
│ نسبة الضريبة يجب أن تكون بين    │  ← Error message
│ 0 و 100                          │
└───────────────────────────────────┘
```

### Tax Rate Not a Number
```
┌───────────────────────────────────┐
│ % نسبة الضريبة              %   │
│ abc                               │
│ يرجى إدخال رقم صحيح              │  ← Error message
└───────────────────────────────────┘
```

## Color Scheme

### Light Mode
- Background: `Colors.grey[100]`
- Card: White
- Primary: Blue
- Error: Red
- Success: Green

### Dark Mode
- Background: Dark (default theme)
- Card: Dark elevated
- Primary: Blue
- Error: Red
- Success: Green

## Example Data

### Sample Configuration
```
Store Name: سوبر ماركت النجمة
Store Address: شارع الملك فيصل، الرياض
              المملكة العربية السعودية
Primary Phone: 0112345678
Additional Phones:
  - 0501234567
  - 0551234567
Tax Rate: 15.0%
```

### Storage Keys
```dart
SharedPreferences Keys:
  'store_name'              → String
  'store_address'           → String
  'store_phone'             → String
  'store_phones_additional' → List<String>
  'tax_rate'                → double
```

## Code Example for Reading Settings

```dart
// In your invoice generation code
final prefs = await SharedPreferences.getInstance();

// Header
final storeName = prefs.getString('store_name') ?? 'اسم المتجر';
final storeAddress = prefs.getString('store_address') ?? '';
final primaryPhone = prefs.getString('store_phone') ?? '';
final additionalPhones = prefs.getStringList('store_phones_additional') ?? [];

// Tax calculation
final taxRate = prefs.getDouble('tax_rate') ?? 0.0;
final subtotal = 100.0; // Your calculation
final taxAmount = subtotal * (taxRate / 100);
final total = subtotal + taxAmount;

// Print on invoice
print('$storeName');
print('$storeAddress');
print('Tel: $primaryPhone');
for (var phone in additionalPhones) {
  print('Tel: $phone');
}
print('-------------------');
print('Subtotal: $subtotal');
print('Tax ($taxRate%): $taxAmount');
print('Total: $total');
```
