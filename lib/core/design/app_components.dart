import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/barcode_input.dart';
import 'app_tokens.dart';

/// ✅ عنوان الصفحة: سطر كبير + سطر صغير تحته.
class AppPageTitle extends StatelessWidget {
  final String title;
  final String? subtitle;

  const AppPageTitle({super.key, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    if (subtitle == null || subtitle!.isEmpty) {
      return Text(title, style: AppText.pageTitle);
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppText.pageTitle),
        const SizedBox(height: 1),
        Text(subtitle!, style: AppText.pageSubtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

/// ✅ زر داخل شريط التطبيق بنص واضح بدل أيقونة صامتة.
class AppBarAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  const AppBarAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: AppPalette.inkSoft,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
        textStyle: const TextStyle(fontFamily: AppFont.family, fontSize: 13.5, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
      ),
    );
  }
}

/// ✅ الزر الأساسي في شريط التطبيق (الإجراء الأهم في الصفحة).
class AppBarPrimaryAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  const AppBarPrimaryAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppPalette.brand,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
        textStyle: const TextStyle(fontFamily: AppFont.family, fontSize: 13.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// ✅ بطاقة سطح بيضاء بحدود رقيقة.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final VoidCallback? onTap;
  final bool hoverable;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    this.margin = EdgeInsets.zero,
    this.color,
    this.onTap,
    this.hoverable = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppPalette.surface,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppPalette.border),
      ),
      child: child,
    );

    if (onTap == null) {
      return Padding(padding: margin, child: content);
    }

    return Padding(
      padding: margin,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.mdAll,
        child: InkWell(
          borderRadius: AppRadius.mdAll,
          hoverColor: AppPalette.hover,
          onTap: onTap,
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: color ?? AppPalette.surface,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: AppPalette.border),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// ✅ حقل بحث موحّد: أيقونة يمين، ونص إرشادي، وإجراءات في الطرف.
class AppSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final Widget? trailing;
  final IconData icon;
  final bool autofocus;
  final FocusNode? focusNode;

  /// ✅ بيتحط افتراضيًا على كل حقول البحث في التطبيق: بيحوّل الأرقام العربية
  /// لإنجليزية ويشيل علامات الاتجاه، عشان الاسكانر يطلع نفس الباركود مهما
  /// كانت لغة الكيبورد.
  final List<TextInputFormatter>? inputFormatters;

  const AppSearchField({
    super.key,
    required this.controller,
    required this.hint,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.trailing,
    this.icon = Icons.search,
    this.autofocus = false,
    this.focusNode,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        onTap: onTap,
        inputFormatters:
            inputFormatters ?? const [BarcodeInputFormatter()],
        textAlignVertical: TextAlignVertical.center,
        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, size: 20, color: AppPalette.muted),
          suffixIcon: trailing,
          filled: true,
          fillColor: AppPalette.surface,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.md),
          border: OutlineInputBorder(
            borderRadius: AppRadius.smAll,
            borderSide: const BorderSide(color: AppPalette.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: AppRadius.smAll,
            borderSide: const BorderSide(color: AppPalette.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: AppRadius.smAll,
            borderSide: const BorderSide(color: AppPalette.brand, width: 1.5),
          ),
        ),
      ),
    );
  }
}

enum AppBadgeTone { neutral, brand, success, warning, danger, info }

/// ✅ شارة صغيرة للحالة أو العدد.
class AppBadge extends StatelessWidget {
  final String label;
  final AppBadgeTone tone;
  final IconData? icon;

  const AppBadge({
    super.key,
    required this.label,
    this.tone = AppBadgeTone.neutral,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    late final Color fg;
    late final Color bg;
    switch (tone) {
      case AppBadgeTone.brand:
        fg = AppPalette.brandDeep;
        bg = AppPalette.brandTint;
        break;
      case AppBadgeTone.success:
        fg = AppPalette.success;
        bg = AppPalette.successTint;
        break;
      case AppBadgeTone.warning:
        fg = AppPalette.warning;
        bg = AppPalette.warningTint;
        break;
      case AppBadgeTone.danger:
        fg = AppPalette.danger;
        bg = AppPalette.dangerTint;
        break;
      case AppBadgeTone.info:
        fg = AppPalette.info;
        bg = AppPalette.infoTint;
        break;
      case AppBadgeTone.neutral:
        fg = AppPalette.inkSoft;
        bg = AppPalette.surfaceSoft;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: AppRadius.smAll),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
          ),
        ],
      ),
    );
  }
}

/// ✅ رقم مختصر مع وصف: يستخدم في شرائط الملخص أعلى الصفحات.
class AppStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? accent;

  const AppStat({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final color = accent ?? AppPalette.brand;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: AppRadius.smAll,
        border: Border.all(color: AppPalette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: AppSpace.sm),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppPalette.muted)),
              Text(value, style: AppText.number.copyWith(fontSize: 13)),
            ],
          ),
        ],
      ),
    );
  }
}

/// ✅ حالة فراغ: أيقونة + عنوان + سطر توضيحي.
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(color: AppPalette.surfaceSoft, shape: BoxShape.circle),
            child: Icon(icon, size: 26, color: AppPalette.muted),
          ),
          const SizedBox(height: AppSpace.md),
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppPalette.inkSoft)),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpace.xs),
            Text(subtitle!, style: AppText.muted, textAlign: TextAlign.center),
          ],
          if (action != null) ...[
            const SizedBox(height: AppSpace.lg),
            action!,
          ],
        ],
      ),
    );
  }
}

/// ✅ رأس جدول: أعمدة بنفس أعراض الصفوف تحته.
class AppTableHeader extends StatelessWidget {
  final List<Widget> cells;
  final EdgeInsetsGeometry padding;

  const AppTableHeader({
    super.key,
    required this.cells,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: const BoxDecoration(
        color: AppPalette.surfaceSoft,
        border: Border(
          top: BorderSide(color: AppPalette.border),
          bottom: BorderSide(color: AppPalette.border),
        ),
      ),
      child: Row(children: cells),
    );
  }
}

/// ✅ فاصل رأسي رقيق بين أقسام الشاشة.
class AppVBar extends StatelessWidget {
  final double height;
  const AppVBar({super.key, this.height = 20});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
      color: AppPalette.border,
    );
  }
}
