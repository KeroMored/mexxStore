import 'package:flutter/material.dart';

/// ✅ رموز التصميم الموحّدة: مسافات، حواف، ألوان، ظلال، ونصوص.
/// كل الشاشات تقرأ من هنا حتى يبقى الشكل واحداً في كل التطبيق.
class AppSpace {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
}

/// لوحة الألوان مأخوذة من شعار المتجر: أسود الشعار للأسطح الداكنة،
/// والكورال (Coral) لون أساسي واحد فقط. الأخضر/الكهرماني/الأحمر تبقى دلالات.
class AppPalette {
  // الأسطح
  static const Color canvas = Color(0xFFF5F5F7); // خلفية الصفحة
  static const Color surface = Color(0xFFFFFFFF); // البطاقات
  static const Color surfaceSoft = Color(0xFFF7F7F9); // رؤوس الجداول
  static const Color hover = Color(0xFFF3F2F4);

  // الحدود
  static const Color border = Color(0xFFE6E6EA);
  static const Color borderStrong = Color(0xFFC9CACE);

  // النصوص - من أسود الشعار
  static const Color ink = Color(0xFF1B1C1E);
  static const Color inkSoft = Color(0xFF3A3C40);
  static const Color muted = Color(0xFF6B6E74);

  // اللون الأساسي: كورال الشعار
  static const Color brand = Color(0xFFE04B4F);
  static const Color brandDeep = Color(0xFFB33438);
  static const Color brandTint = Color(0xFFFCECEC);

  // حالات (تبقى كما هي)
  static const Color success = Color(0xFF0F7A55);
  static const Color successTint = Color(0xFFE6F6EF);
  static const Color warning = Color(0xFFB54708);
  static const Color warningTint = Color(0xFFFEF3E6);
  static const Color danger = Color(0xFFB42318);
  static const Color dangerTint = Color(0xFFFEECEB);
  static const Color info = Color(0xFF175CD3);
  static const Color infoTint = Color(0xFFEFF4FF);

  // الشريط الجانبي - أسود الشعار
  static const Color sidebar = Color(0xFF202124);
  static const Color sidebarRaised = Color(0xFF2C2E32);
  static const Color sidebarInk = Color(0xFFF2F3F5);
  static const Color sidebarMuted = Color(0xFF9AA0A6);
}

class AppShadow {
  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x0A101828), blurRadius: 2, offset: Offset(0, 1)),
  ];

  static const List<BoxShadow> raised = [
    BoxShadow(color: Color(0x12101828), blurRadius: 8, offset: Offset(0, 2)),
    BoxShadow(color: Color(0x08101828), blurRadius: 2, offset: Offset(0, 1)),
  ];
}

/// ✅ عائلة الخط الواحدة للتطبيق (معرّفة في pubspec بأوزان 400 و 700).
class AppFont {
  static const String family = 'NotoSansArabic';
}

class AppText {
  static const TextStyle pageTitle = TextStyle(
    fontFamily: AppFont.family,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppPalette.ink,
    height: 1.35,
  );

  static const TextStyle pageSubtitle = TextStyle(
    fontFamily: AppFont.family,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppPalette.muted,
    height: 1.3,
  );

  static const TextStyle section = TextStyle(
    fontFamily: AppFont.family,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppPalette.ink,
  );

  static const TextStyle body = TextStyle(
    fontFamily: AppFont.family,
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    color: AppPalette.inkSoft,
    height: 1.45,
  );

  static const TextStyle muted = TextStyle(
    fontFamily: AppFont.family,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppPalette.muted,
  );

  static const TextStyle number = TextStyle(
    fontFamily: AppFont.family,
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    color: AppPalette.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle tableHeader = TextStyle(
    fontFamily: AppFont.family,
    fontSize: 11.5,
    fontWeight: FontWeight.w700,
    color: AppPalette.muted,
    letterSpacing: 0.2,
  );
}
