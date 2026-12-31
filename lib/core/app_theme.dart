import 'package:flutter/material.dart';
import 'design/app_tokens.dart';

// AppColors class for easy access throughout the app
class AppColors {
  // Primary colors
  static const Color primary = AppPalette.brand;
  static const Color primaryDark = AppPalette.brandDeep;
  static const Color appBarPrimary = AppPalette.brand;

  // Background colors
  static const Color background = AppPalette.surface;
  static const Color backgroundDark = AppPalette.sidebar;

  // Accent colors
  static const Color accentGreen = AppPalette.success;
  static const Color warningOrange = AppPalette.warning;
  static const Color errorRed = AppPalette.danger;

  // Surface colors
  static const Color surface = AppPalette.surface;
  static const Color surfaceDark = AppPalette.sidebarRaised;

  // Text colors
  static const Color textPrimary = AppPalette.ink;
  static const Color textSecondary = AppPalette.muted;

  // Other
  static const Color divider = AppPalette.border;
}

class AppTheme {
  // Professional color palette (kept for backward compatibility)
  static const Color primaryBlue = AppPalette.brand;
  static const Color primaryDark = AppPalette.brandDeep;
  static const Color accentGreen = AppPalette.success;
  static const Color warningOrange = AppPalette.warning;
  static const Color errorRed = AppPalette.danger;
  static const Color backgroundLight = AppPalette.canvas;
  static const Color surfaceWhite = AppPalette.surface;
  static const Color textPrimary = AppPalette.ink;
  static const Color textSecondary = AppPalette.muted;
  static const Color dividerColor = AppPalette.border;

  /// ✅ خط التطبيق: Noto Sans Arabic (معلن في pubspec بأوزان 400 و 700).
  static const String fontFamily = AppFont.family;

  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      colorScheme: ColorScheme.light(
        primary: AppPalette.brand,
        onPrimary: Colors.white,
        primaryContainer: AppPalette.brandTint,
        onPrimaryContainer: AppPalette.brandDeep,
        secondary: AppPalette.success,
        onSecondary: Colors.white,
        error: AppPalette.danger,
        onError: Colors.white,
        surface: AppPalette.surface,
        onSurface: AppPalette.ink,
        outline: AppPalette.borderStrong,
        outlineVariant: AppPalette.border,
      ),
      scaffoldBackgroundColor: AppPalette.canvas,
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
    );

    final textTheme = base.textTheme.apply(
      bodyColor: AppPalette.ink,
      displayColor: AppPalette.ink,
      fontFamily: fontFamily,
    );

    return base.copyWith(
      // ===== شريط التطبيق =====
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 62,
        backgroundColor: AppPalette.surface,
        foregroundColor: AppPalette.ink,
        surfaceTintColor: Colors.transparent,
        titleSpacing: AppSpace.xl,
        iconTheme: IconThemeData(color: AppPalette.inkSoft, size: 20),
        actionsIconTheme: IconThemeData(color: AppPalette.inkSoft, size: 20),
        titleTextStyle: AppText.pageTitle,
        shape: Border(bottom: BorderSide(color: AppPalette.border)),
      ),

      // ===== البطاقات =====
      cardTheme: const CardThemeData(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.mdAll,
          side: BorderSide(color: AppPalette.border),
        ),
      ),

      // ===== الأزرار =====
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: AppPalette.brand,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppPalette.border,
          disabledForegroundColor: AppPalette.muted,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.smAll),
          textStyle: const TextStyle(fontFamily: fontFamily, fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.2),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppPalette.inkSoft,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.smAll),
          side: const BorderSide(color: AppPalette.borderStrong),
          textStyle: const TextStyle(fontFamily: fontFamily, fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.2),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppPalette.brand,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.smAll),
          textStyle: const TextStyle(fontFamily: fontFamily, fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.2),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AppPalette.inkSoft,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.smAll),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        elevation: 2,
        backgroundColor: AppPalette.brand,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
      ),

      // ===== الحقول =====
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppPalette.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.md),
        border: const OutlineInputBorder(
          borderRadius: AppRadius.smAll,
          borderSide: BorderSide(color: AppPalette.border),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: AppRadius.smAll,
          borderSide: BorderSide(color: AppPalette.border),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: AppRadius.smAll,
          borderSide: BorderSide(color: AppPalette.brand, width: 1.5),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: AppRadius.smAll,
          borderSide: BorderSide(color: AppPalette.danger),
        ),
        focusedErrorBorder: const OutlineInputBorder(
          borderRadius: AppRadius.smAll,
          borderSide: BorderSide(color: AppPalette.danger, width: 1.5),
        ),
        labelStyle: const TextStyle(color: AppPalette.muted, fontSize: 13),
        floatingLabelStyle: const TextStyle(color: AppPalette.brand, fontSize: 13, fontWeight: FontWeight.w600),
        hintStyle: const TextStyle(color: AppPalette.muted, fontSize: 13),
        helperStyle: const TextStyle(color: AppPalette.muted, fontSize: 11.5),
        errorStyle: const TextStyle(color: AppPalette.danger, fontSize: 11.5),
      ),

      // ===== النوافذ والقوائم =====
      dialogTheme: const DialogThemeData(
        elevation: 8,
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: AppPalette.ink,
          fontSize: 16.5,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: AppPalette.inkSoft,
          fontSize: 13.5,
          height: 1.5,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.mdAll,
          side: const BorderSide(color: AppPalette.border),
        ),
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          color: AppPalette.inkSoft,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppPalette.ink,
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: const TextStyle(fontFamily: fontFamily, fontSize: 11.5, color: Colors.white),
        waitDuration: const Duration(milliseconds: 400),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppPalette.ink,
        contentTextStyle: const TextStyle(fontFamily: fontFamily, fontSize: 13, color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
        insetPadding: const EdgeInsets.all(AppSpace.lg),
      ),

      // ===== التنقل (للنوافذ الضيقة) =====
      navigationBarTheme: NavigationBarThemeData(
        height: 66,
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: AppPalette.brandTint,
        indicatorShape: const RoundedRectangleBorder(borderRadius: AppRadius.smAll),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: fontFamily,
            fontSize: 11.5,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600,
            color: states.contains(WidgetState.selected) ? AppPalette.brandDeep : AppPalette.muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 20,
            color: states.contains(WidgetState.selected) ? AppPalette.brand : AppPalette.muted,
          ),
        ),
      ),

      tabBarTheme: const TabBarThemeData(
        labelColor: AppPalette.brandDeep,
        unselectedLabelColor: AppPalette.muted,
        indicatorColor: AppPalette.brand,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: AppPalette.border,
        labelStyle: TextStyle(fontFamily: fontFamily, fontSize: 13, fontWeight: FontWeight.w700),
        unselectedLabelStyle: TextStyle(fontFamily: fontFamily, fontSize: 13, fontWeight: FontWeight.w600),
      ),

      // ===== عناصر مساعدة =====
      dividerTheme: const DividerThemeData(
        color: AppPalette.border,
        space: 1,
        thickness: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppPalette.surfaceSoft,
        selectedColor: AppPalette.brandTint,
        side: const BorderSide(color: AppPalette.border),
        labelStyle: const TextStyle(fontFamily: fontFamily, color: AppPalette.inkSoft, fontSize: 12, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: 2),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.smAll),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
        iconColor: AppPalette.muted,
        textColor: AppPalette.ink,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.all(8),
        radius: const Radius.circular(4),
        thumbColor: WidgetStateProperty.all(AppPalette.borderStrong),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppPalette.brand,
        linearMinHeight: 2,
      ),

      // ===== النصوص =====
      textTheme: textTheme.copyWith(
        displayLarge: AppText.pageTitle.copyWith(fontSize: 30, fontWeight: FontWeight.w800),
        displayMedium: AppText.pageTitle.copyWith(fontSize: 26, fontWeight: FontWeight.w800),
        displaySmall: AppText.pageTitle.copyWith(fontSize: 22),
        headlineLarge: AppText.pageTitle.copyWith(fontSize: 20),
        headlineMedium: AppText.pageTitle,
        headlineSmall: AppText.pageTitle.copyWith(fontSize: 16.5),
        titleLarge: AppText.section.copyWith(fontSize: 15),
        titleMedium: AppText.section,
        titleSmall: AppText.section.copyWith(fontSize: 13),
        bodyLarge: AppText.body.copyWith(fontSize: 14.5),
        bodyMedium: AppText.body,
        bodySmall: AppText.muted.copyWith(fontSize: 11.5),
        labelLarge: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppPalette.ink),
        labelMedium: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppPalette.muted),
        labelSmall: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppPalette.muted),
      ).apply(fontFamily: fontFamily),
    );
  }
}
