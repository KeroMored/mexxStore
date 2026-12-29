# Thermal Printer Usage Guide

## Quick Start

### Basic Usage

```dart
import 'package:managementapp/core/utils/thermal_printer.dart';
import 'package:managementapp/core/database/app_database.dart';

// In your widget/screen
Future<void> printInvoice() async {
  // Get the sale and its items from database
  final sale = await database.getSale(saleId);
  final items = await database.getSaleItems(saleId);
  
  // Print!
  await ThermalPrinter.printThermalInvoice(
    context,
    sale,
    items,
  );
}
```

## Complete Example

### From Sales Archive Screen

```dart
// In your sales archive or POS screen
ListTile(
  title: Text('Sale #${sale.id}'),
  trailing: IconButton(
    icon: Icon(Icons.print),
    onPressed: () async {
      // Fetch sale items
      final items = await database.salesDao.getSaleItems(sale.id);
      
      // Print thermal invoice
      await ThermalPrinter.printThermalInvoice(
        context,
        sale,
        items,
      );
    },
  ),
)
```

## What Happens When You Print

### 1. Data Loading
```
✓ Loads Arabic fonts (Regular + Bold)
✓ Loads store logo
✓ Loads store info from SharedPreferences:
  - Store name
  - Store address
  - Primary phone
  - Additional phones
  - Tax rate
```

### 2. Tax Calculation
```dart
// Automatically calculates tax based on settings
final taxRate = 14.0;  // From SharedPreferences
final subtotal = 100.0;
final taxAmount = subtotal * (14.0 / 100) = 14.0;
final total = subtotal + taxAmount = 114.0;
```

### 3. PDF Generation
```
✓ Creates thermal-sized PDF (80mm paper)
✓ RTL text direction for Arabic
✓ Proper fonts and spacing
✓ All exact specifications applied
```

### 4. Printer Selection
```
✓ Finds all available printers
✓ Filters out virtual printers (PDF, OneNote, etc.)
✓ Selects first real thermal printer
✓ Sends print job
```

### 5. User Feedback
```
✓ Success: "تمت الطباعة على: [Printer Name]" (Green)
✓ Error: "فشل الطباعة: [Error]" (Red)
```

## Invoice Layout Breakdown

```
┌─────────────────────────────┐
│ HEADER SECTION              │
│ - Logo (70x70)              │
│ - Phone numbers (10pt)      │
│ - Address (10pt, 2 lines)   │
├─────────────────────────────┤
│ ORDER INFO SECTION          │
│ - Order # (9pt bold)        │
│ - Date (9pt regular)        │
├─────────────────────────────┤
│ ITEMS SECTION               │
│ - Name  (qty)   Price       │
│ - Each item: 10pt bold      │
├─────────────────────────────┤
│ TOTALS SECTION              │
│ - Discount (if > 0)         │
│ - Tax (if > 0)              │
│ ═══════════════════════════ │
│ - TOTAL (12pt bold)         │
├─────────────────────────────┤
│ FOOTER SECTION              │
│ - Thank you message (9pt)   │
└─────────────────────────────┘
```

## Settings Integration

### Before First Use

1. Go to **Settings** → **إعدادات الفاتورة** (Invoice Settings)
2. Fill in:
   - ✅ Store Name (required)
   - ✅ Store Address (optional)
   - ✅ Primary Phone (optional)
   - ✅ Additional Phones (optional)
   - ✅ Tax Rate (required, can be 0)
3. Click **حفظ الإعدادات** (Save Settings)

### Tax Configuration Examples

```dart
// No tax
Tax Rate: 0

// 14% tax (VAT)
Tax Rate: 14.0

// 15% tax
Tax Rate: 15.0

// 5% tax
Tax Rate: 5.0
```

## Printer Requirements

### Supported Printers
- ✅ 80mm thermal printers
- ✅ POS receipt printers
- ✅ Any printer connected to the system

### NOT Supported (Automatically Filtered)
- ❌ PDF printers
- ❌ Microsoft Print to PDF
- ❌ OneNote
- ❌ XPS Document Writer
- ❌ Fax

## Error Handling

### Common Errors

**1. No Printers Found**
```
Error: "لا توجد طابعات متاحة"
Solution: Connect a physical printer
```

**2. Font Loading Error**
```
Error: "Unable to load asset"
Solution: Ensure fonts exist in assets/fonts/
```

**3. Logo Loading Error**
```
Error: "Unable to load asset"
Solution: Ensure Logo1.jpg exists in assets/images/
```

**4. SharedPreferences Error**
```
Error: Settings not loaded
Solution: Go to Invoice Settings and save configuration
```

## Testing Your Printer

### Test Print Function

```dart
Future<void> testPrint() async {
  // Create a test sale
  final testSale = Sale(
    id: 999,
    createdAt: DateTime.now(),
    subtotal: 100.0,
    discount: 10.0,
    total: 90.0,
    date: DateTime.now(),
    barcode: 'TEST123',
  );

  // Create test items
  final testItems = [
    SaleItem(
      id: 1,
      saleId: 999,
      itemId: 1,
      itemCode: 'TEST001',
      itemName: 'اختبار المنتج',
      qty: 2,
      price: 50.0,
      lineTotal: 100.0,
    ),
  ];

  // Print
  await ThermalPrinter.printThermalInvoice(
    context,
    testSale,
    testItems,
  );
}
```

## Example Output

### With Tax (14%)

```
        [LOGO]

    0112345678
    0501234567
شارع الملك فيصل، الرياض
  المملكة العربية السعودية
──────────────────────────
رقم: 123
التاريخ: 2026-09-30 14:30
──────────────────────────
أرز بسمتي  (2)      50.00
سكر أبيض  (1)       25.00
شاي أخضر  (3)       45.00
──────────────────────────
الخصم:             -10.00
الضريبة:            15.40
══════════════════════════
الإجمالي:      125.40 ج.م

    شكراً لزيارتكم
```

### Without Tax (0%)

```
        [LOGO]

    0112345678
شارع الملك فيصل، الرياض
──────────────────────────
رقم: 124
التاريخ: 2026-09-30 15:00
──────────────────────────
أرز بسمتي  (2)      50.00
سكر أبيض  (1)       25.00
══════════════════════════
الإجمالي:       75.00 ج.م

    شكراً لزيارتكم
```

### With Discount, No Tax

```
        [LOGO]

    0112345678
──────────────────────────
رقم: 125
التاريخ: 2026-09-30 16:00
──────────────────────────
أرز بسمتي  (2)      50.00
سكر أبيض  (1)       25.00
شاي أخضر  (3)       45.00
──────────────────────────
الخصم:             -20.00
══════════════════════════
الإجمالي:      100.00 ج.م

    شكراً لزيارتكم
```

## Advanced Usage

### Custom Print with Different Logo

```dart
// If you want to use a different logo temporarily
// Modify the thermal_printer.dart file to accept optional logo path
```

### Batch Printing

```dart
Future<void> printMultipleInvoices(List<int> saleIds) async {
  for (final saleId in saleIds) {
    final sale = await database.getSale(saleId);
    final items = await database.getSaleItems(saleId);
    
    await ThermalPrinter.printThermalInvoice(
      context,
      sale,
      items,
    );
    
    // Small delay between prints
    await Future.delayed(Duration(seconds: 1));
  }
}
```

## Troubleshooting

### Print Quality Issues

**Problem:** Text is cut off
- Check paper width setting (should be 80mm)
- Verify printer is configured for 80mm

**Problem:** Arabic text not displaying
- Ensure fonts are loaded correctly
- Check RTL text direction is set

**Problem:** Logo not printing
- Verify logo file exists
- Check logo dimensions (70x70)
- Try different image format if needed

### Performance Issues

**Problem:** Slow printing
- Font loading is done once per print
- Consider caching SharedPreferences data
- Ensure printer connection is stable

## Best Practices

1. ✅ **Always configure Invoice Settings before first use**
2. ✅ **Test print with sample data first**
3. ✅ **Keep store info up to date**
4. ✅ **Use physical printers for production**
5. ✅ **Handle errors gracefully with user feedback**
6. ✅ **Check mounted state before showing SnackBars**

## Summary

The thermal printer is now:
- ✅ Fully configured and ready to use
- ✅ Integrated with Invoice Settings
- ✅ Supports tax calculation
- ✅ Follows exact specifications
- ✅ Production-ready
- ✅ Easy to use (single method call)

Just call:
```dart
await ThermalPrinter.printThermalInvoice(context, sale, items);
```

That's it! 🎉
