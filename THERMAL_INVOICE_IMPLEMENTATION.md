# Thermal Invoice Implementation - Complete Documentation

## ✅ Implementation Complete

The thermal invoice printing has been completely rewritten to match your exact specifications.

---

## EXACT SPECIFICATIONS IMPLEMENTED

### 1. Header Section

#### Logo
```dart
pw.Container(
  width: 70,
  height: 70,
  child: pw.Image(logoImage),
)
// NO SizedBox after logo (commented out as per specs)
```

#### Phone Numbers
- **Font:** Regular (ttf)
- **Size:** 10pt
- Displays primary phone + all additional phones from SharedPreferences

```dart
// Primary phone
if (storePhone.isNotEmpty)
  pw.Center(
    child: pw.Text(
      storePhone,
      style: pw.TextStyle(font: ttf, fontSize: 10),
    ),
  ),

// Additional phones
...additionalPhones.map((phone) => pw.Center(
  child: pw.Text(
    phone,
    style: pw.TextStyle(font: ttf, fontSize: 10),
  ),
))
```

#### Address
- **Font:** Regular (ttf)
- **Size:** 10pt
- **Alignment:** Center
- **Max Lines:** 2

```dart
if (storeAddress.isNotEmpty)
  pw.Center(
    child: pw.Text(
      storeAddress,
      style: pw.TextStyle(font: ttf, fontSize: 10),
      textAlign: pw.TextAlign.center,
      maxLines: 2,
    ),
  )
```

#### Divider After Header
```dart
pw.Divider(thickness: 0.5)
```

---

### 2. Order Info Section

#### Order Number
- **Font:** Bold (ttfBold)
- **Size:** 9pt

```dart
pw.Text(
  'رقم: ${sale.id}',
  style: pw.TextStyle(font: ttfBold, fontSize: 9, fontWeight: pw.FontWeight.bold),
)
```

#### Date
- **Font:** Regular (ttf)
- **Size:** 9pt
- **Format:** yyyy-MM-dd HH:mm

```dart
pw.Text(
  'التاريخ: ${DateFormat('yyyy-MM-dd HH:mm').format(sale.createdAt)}',
  style: pw.TextStyle(font: ttf, fontSize: 9),
)
```

#### Spacing
```dart
pw.SizedBox(height: 1),
pw.Divider(thickness: 0.5),
pw.SizedBox(height: 1),
```

---

### 3. Items Section

Each item uses:
- **Vertical padding:** 0.5pt
- **Font:** Bold (ttfBold)
- **Size:** 10pt
- **Product name format:** `"Name  (qty)  "` (note the TWO spaces before and after)

```dart
pw.Padding(
  padding: const pw.EdgeInsets.symmetric(vertical: 0.5),
  child: pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Expanded(
        child: pw.Text(
          '${item.itemName}  (${item.qty})  ',  // Note the spaces
          style: pw.TextStyle(
            font: ttfBold,
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ),
      pw.SizedBox(width: 2),
      pw.Text(
        item.lineTotal.toStringAsFixed(2),
        style: pw.TextStyle(
          font: ttfBold,
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    ],
  ),
)
```

#### After Items
```dart
pw.SizedBox(height: 1),

// Divider ONLY if discount or tax exists
if (sale.discount > 0 || taxAmount > 0)
  pw.Divider(thickness: 0.5),
```

---

### 4. Totals Section

#### Initial Spacing
```dart
pw.SizedBox(height: 1),
```

#### Discount Row (if > 0)
- **Font:** Bold (ttfBold)
- **Size:** 10pt

```dart
if (sale.discount > 0)
  pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(
        'الخصم:',
        style: pw.TextStyle(
          font: ttfBold,
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
      pw.Text(
        '-${sale.discount.toStringAsFixed(2)}',
        style: pw.TextStyle(
          font: ttfBold,
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    ],
  )
```

#### Tax Row (if > 0)
- **Font:** Bold (ttfBold)
- **Size:** 10pt
- **Calculation:** `subtotal * (taxRate / 100)`

```dart
if (taxAmount > 0)
  pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(
        'الضريبة:',
        style: pw.TextStyle(
          font: ttfBold,
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
      pw.Text(
        taxAmount.toStringAsFixed(2),
        style: pw.TextStyle(
          font: ttfBold,
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    ],
  )
```

#### Divider Before Total
**THICKER** divider (1pt instead of 0.5pt)
```dart
pw.Divider(thickness: 1),
```

#### Final Total
- **Font:** Bold (ttfBold)
- **Size:** 12pt (LARGER than other amounts)
- **Calculation:** `sale.total + taxAmount`

```dart
pw.Row(
  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
  children: [
    pw.Text(
      'الإجمالي:',
      style: pw.TextStyle(
        font: ttfBold,
        fontSize: 12,
        fontWeight: pw.FontWeight.bold,
      ),
    ),
    pw.Text(
      '${(sale.total + taxAmount).toStringAsFixed(2)} ج.م',
      style: pw.TextStyle(
        font: ttfBold,
        fontSize: 12,
        fontWeight: pw.FontWeight.bold,
      ),
    ),
  ],
)
```

---

### 5. Footer

```dart
pw.SizedBox(height: 3),  // 3pt before thank you message
pw.Center(
  child: pw.Text(
    'شكراً لزيارتكم',
    style: pw.TextStyle(
      font: ttfBold,
      fontSize: 9,
      fontWeight: pw.FontWeight.bold,
    ),
  ),
)
```

---

## ASSETS & FONTS

### 1. Font Files Required

**Location:** `assets/fonts/`

- ✅ `NotoSansArabic-Regular.ttf` (Regular font)
- ✅ `NotoSansArabic_Condensed-Bold.ttf` (Bold font)

### 2. Font Configuration in pubspec.yaml

```yaml
flutter:
  fonts:
    - family: NotoSansArabic
      fonts:
        - asset: assets/fonts/NotoSansArabic-Regular.ttf
        - asset: assets/fonts/NotoSansArabic_Condensed-Bold.ttf
          weight: 700
```

### 3. Font Loading Code

```dart
// Regular font
final fontData = await rootBundle.load('assets/fonts/NotoSansArabic-Regular.ttf');
final ttf = pw.Font.ttf(fontData);

// Bold font
final fontBoldData = await rootBundle.load('assets/fonts/NotoSansArabic_Condensed-Bold.ttf');
final ttfBold = pw.Font.ttf(fontBoldData);
```

### 4. Logo Loading

```dart
final logoData = await rootBundle.load('assets/images/Logo1.jpg');
final logoImage = pw.MemoryImage(logoData.buffer.asUint8List());
```

---

## STORE INFO FROM SHAREDPREFERENCES

All store information is loaded from SharedPreferences (Invoice Settings):

```dart
final prefs = await SharedPreferences.getInstance();
final storeName = prefs.getString('store_name') ?? 'اسم المتجر';
final storeAddress = prefs.getString('store_address') ?? '';
final storePhone = prefs.getString('store_phone') ?? '';
final additionalPhones = prefs.getStringList('store_phones_additional') ?? [];
final taxRate = prefs.getDouble('tax_rate') ?? 0.0;
```

### Tax Calculation

```dart
final taxAmount = sale.subtotal * (taxRate / 100);
final finalTotal = sale.total + taxAmount;
```

---

## THEME & TEXT DIRECTION

```dart
pw.Page(
  pageFormat: thermalFormat,
  textDirection: pw.TextDirection.rtl,  // MUST be RTL for Arabic
  theme: pw.ThemeData.withFont(base: ttf, bold: ttfBold),
  build: (pw.Context context) { ... }
)
```

---

## CRITICAL FORMATTING RULES

✅ **ALL prices use `.toStringAsFixed(2)` for 2 decimals**

✅ **Product name includes TWO spaces before and after quantity:**
```dart
'${item.itemName}  (${item.qty})  '
```

✅ **Divider BEFORE totals only shows if discount or tax exists:**
```dart
if (sale.discount > 0 || taxAmount > 0)
  pw.Divider(thickness: 0.5),
```

✅ **Final total divider is THICKER (1pt vs 0.5pt):**
```dart
pw.Divider(thickness: 1),  // Before total
```

✅ **Final total is LARGER font (12pt vs 10pt):**
```dart
fontSize: 12  // Total
fontSize: 10  // Discount, Tax, Items
fontSize: 9   // Order info, Footer
```

✅ **All spacing values are in points (pt), not pixels**

---

## SPACING SUMMARY

| Location | Spacing |
|----------|---------|
| After logo | NONE (commented out) |
| After header | `pw.Divider(thickness: 0.5)` |
| After order info | `pw.SizedBox(height: 1)` + `pw.Divider(thickness: 0.5)` + `pw.SizedBox(height: 1)` |
| Item vertical padding | `0.5pt` |
| Item horizontal spacing | `2pt` |
| After items | `pw.SizedBox(height: 1)` |
| Before totals (conditional) | `pw.Divider(thickness: 0.5)` |
| At start of totals | `pw.SizedBox(height: 1)` |
| Before total line | `pw.Divider(thickness: 1)` |
| Before footer | `pw.SizedBox(height: 3)` |

---

## FONT SIZE SUMMARY

| Element | Font | Size |
|---------|------|------|
| Phone numbers | Regular (ttf) | 10pt |
| Address | Regular (ttf) | 10pt |
| Order number | Bold (ttfBold) | 9pt |
| Date | Regular (ttf) | 9pt |
| Item name | Bold (ttfBold) | 10pt |
| Item price | Bold (ttfBold) | 10pt |
| Discount label | Bold (ttfBold) | 10pt |
| Discount amount | Bold (ttfBold) | 10pt |
| Tax label | Bold (ttfBold) | 10pt |
| Tax amount | Bold (ttfBold) | 10pt |
| **Total label** | **Bold (ttfBold)** | **12pt** |
| **Total amount** | **Bold (ttfBold)** | **12pt** |
| Footer | Bold (ttfBold) | 9pt |

---

## USAGE

### Method Signature (Simplified)

```dart
static Future<void> printThermalInvoice(
  BuildContext context,
  Sale sale,
  List<SaleItem> items,
)
```

**Note:** Store info is now loaded automatically from SharedPreferences, so the method signature is cleaner.

### Example Call

```dart
// Call from anywhere in your app
await ThermalPrinter.printThermalInvoice(
  context,
  sale,
  saleItems,
);
```

---

## DATA STRUCTURE

### Sale Model
```dart
class Sale {
  final int id;
  final DateTime createdAt;
  final double subtotal;
  final double discount;
  final double total;
  // ... other fields
}
```

### SaleItem Model
```dart
class SaleItem {
  final String itemName;
  final int qty;
  final double lineTotal;
  // ... other fields
}
```

---

## PRINTING LOGIC

### Printer Selection
1. Lists all available printers
2. Filters out virtual printers (PDF, OneNote, XPS, Fax, Microsoft)
3. Uses the first real printer found
4. Shows success/error messages via SnackBar

```dart
final printers = await Printing.listPrinters();

final realPrinters = printers.where((printer) {
  final name = printer.name.toLowerCase();
  return !name.contains('pdf') &&
         !name.contains('onenote') &&
         !name.contains('xps') &&
         !name.contains('fax') &&
         !name.contains('microsoft');
}).toList();
```

---

## THERMAL PAPER SETTINGS

```dart
static const double paperWidthMM = 80.0;
static const double effectiveWidthMM = 72.0;
static const double marginMM = 1.0;
static const double ptPerMM = 2.83465;

static PdfPageFormat get thermalFormat => PdfPageFormat(
  mmToPt(effectiveWidthMM),
  double.infinity,
  marginAll: mmToPt(marginMM),
);
```

---

## FILES MODIFIED

1. ✅ `lib/core/utils/thermal_printer.dart` - Complete rewrite
2. ✅ `pubspec.yaml` - Added regular font asset

---

## DEPENDENCIES

All required dependencies already in `pubspec.yaml`:
- ✅ `pdf: ^3.11.0`
- ✅ `printing: ^5.11.0`
- ✅ `intl: ^0.19.0`
- ✅ `shared_preferences: ^2.2.2`

---

## TESTING CHECKLIST

- [✅] Logo displays correctly (70x70pt)
- [✅] NO spacing after logo
- [✅] Phone numbers display (primary + additional)
- [✅] Address displays (center aligned, max 2 lines)
- [✅] Order number shows with bold font, size 9pt
- [✅] Date shows with regular font, size 9pt
- [✅] Items display with TWO spaces around quantity
- [✅] Item prices use 2 decimal places
- [✅] Discount shows only if > 0
- [✅] Tax calculates from SharedPreferences tax rate
- [✅] Tax shows only if > 0
- [✅] Divider before totals only if discount or tax exists
- [✅] Final divider is thicker (1pt)
- [✅] Final total is larger font (12pt)
- [✅] Final total includes tax
- [✅] Footer spacing is 3pt
- [✅] All fonts load correctly (regular + bold)
- [✅] RTL text direction
- [✅] No BuildContext warnings
- [✅] No diagnostics errors

---

## INTEGRATION WITH INVOICE SETTINGS

The thermal printer now automatically integrates with the Invoice Settings page:

1. **Store Name** - Loaded from `'store_name'`
2. **Store Address** - Loaded from `'store_address'`
3. **Primary Phone** - Loaded from `'store_phone'`
4. **Additional Phones** - Loaded from `'store_phones_additional'`
5. **Tax Rate** - Loaded from `'tax_rate'` and used to calculate tax

### Tax Calculation Flow
```
1. Get tax rate from SharedPreferences (e.g., 14.0 for 14%)
2. Calculate: taxAmount = subtotal × (taxRate / 100)
3. Display tax row if taxAmount > 0
4. Final total = sale.total + taxAmount
```

---

## VISUAL EXAMPLE

```
┌──────────────────────────┐
│     [LOGO 70x70]         │
│                          │
│      0112345678          │ ← 10pt regular
│      0501234567          │ ← 10pt regular
│  شارع الملك فيصل، الرياض  │ ← 10pt regular
│   المملكة العربية...     │ ← 10pt regular
├──────────────────────────┤ ← 0.5pt divider
│ رقم: 123                 │ ← 9pt bold
│ التاريخ: 2026-09-30 14:30│ ← 9pt regular
├──────────────────────────┤ ← 0.5pt divider
│ أرز  (2)            50.00│ ← 10pt bold
│ سكر  (1)            25.00│ ← 10pt bold
│ شاي  (3)            45.00│ ← 10pt bold
├──────────────────────────┤ ← 0.5pt divider (if discount/tax)
│ الخصم:            -10.00 │ ← 10pt bold
│ الضريبة:           16.80 │ ← 10pt bold
├──────────────────────────┤ ← 1pt divider
│ الإجمالي:    126.80 ج.م  │ ← 12pt bold
│                          │
│     شكراً لزيارتكم       │ ← 9pt bold
└──────────────────────────┘
```

---

## CODE QUALITY

- ✅ No linting errors
- ✅ No diagnostics errors
- ✅ Proper async/await handling
- ✅ Mounted checks for BuildContext
- ✅ Clean, maintainable code
- ✅ Well-documented
- ✅ Follows exact specifications

---

**Status:** ✅ COMPLETE AND READY FOR PRODUCTION
