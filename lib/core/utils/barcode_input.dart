import 'package:flutter/services.dart';

/// ✅ تنظيف أي نص داخل حقل بحث/باركود من آثار الكيبورد العربي:
///
/// - الأرقام العربية الهندية (٠-٩) والفارسية (۰-۹) بتتحوّل لأرقام إنجليزية
///   لأن الكيبورد العربي في ويندوز بيكتب أرقام عربية على صف الأرقام، والاسكانر
///   بيمشي على نفس الصف، فالباركود كان بيتسجل/بيتقرأ "١٢٣٤" بدل "1234".
/// - الفاصلة العشرية العربية (٫) بتبقى نقطة.
/// - علامات الاتجاه والحروف غير المرئية (LRM/RLM/ALM، محددات التضمين، ZWJ/ZWNJ،
///   BOM) بتتشال لأنها بتلزق في النص وبتخلي المقارنة تفشل رغم إن الشكل واحد.
/// - المسافات **بتفضل زي ما هي**، عشان البحث بالاسم العربي ما يتكسرش.
String normalizeBarcodeInput(String raw) {
  if (raw.isEmpty) return raw;

  final buffer = StringBuffer();

  for (final rune in raw.runes) {
    // أرقام عربية هندية ٠-٩
    if (rune >= 0x0660 && rune <= 0x0669) {
      buffer.writeCharCode(0x30 + (rune - 0x0660));
      continue;
    }
    // أرقام فارسية ۰-۹
    if (rune >= 0x06F0 && rune <= 0x06F9) {
      buffer.writeCharCode(0x30 + (rune - 0x06F0));
      continue;
    }
    // الفاصلة العشرية العربية
    if (rune == 0x066B) {
      buffer.write('.');
      continue;
    }
    // علامات الاتجاه وغيرها من المحارف غير المرئية
    if (_invisibleRunes.contains(rune)) continue;

    buffer.writeCharCode(rune);
  }

  return buffer.toString();
}

/// ✅ نفس التنظيف، وكمان بيشيل المسافات كلها.
/// ده اللي بيتستخدم في مطابقة الباركود نفسه، لأن الباركود مفيهوش مسافات.
String normalizeBarcode(String raw) {
  final cleaned = normalizeBarcodeInput(raw);
  if (cleaned.isEmpty) return cleaned;
  return cleaned.replaceAll(_whitespace, '');
}

/// ✅ نفس التنظيف، بس قبل المقارنة في البحث بالاسم كمان.
String normalizeSearchQuery(String raw) => normalizeBarcodeInput(raw);

final Set<int> _invisibleRunes = {
  0x200B, // zero width space
  0x200C, // ZWNJ
  0x200D, // ZWJ
  0x200E, // LRM
  0x200F, // RLM
  0x061C, // ALM
  0x202A, 0x202B, 0x202C, 0x202D, 0x202E, // bidi embeddings/overrides
  0x2066, 0x2067, 0x2068, 0x2069, // bidi isolates
  0xFEFF, // BOM
  0x00AD, // soft hyphen
  0x0640, // tatweel ـ
};

final RegExp _whitespace = RegExp(r'\s+');

/// ✅ فورماتير بيتحط على حقول البحث/الباركود: أي حرف بيتكتب بيتظبط فوراً،
/// فالنص الظاهر في الحقل نفسه بيبقى ASCII صح مهما كانت لغة الكيبورد.
class BarcodeInputFormatter extends TextInputFormatter {
  const BarcodeInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final cleaned = normalizeBarcodeInput(newValue.text);
    if (cleaned == newValue.text) return newValue;

    // النص اتغيّر: نثبت المؤشر في آخره (الكتابة في الحقل ده بتضيف في الآخر)
    return TextEditingValue(
      text: cleaned,
      selection: TextSelection.collapsed(offset: cleaned.length),
    );
  }
}
