import 'package:flutter/material.dart';

/// ✅ إظهار/إخفاء أسعار الشراء في الشاشات (عرض فقط).
///
/// ملاحظة صريحة: هذا حجاب بسيط وليس حماية. أي شخص يعرف الرمز يرى الأسعار،
/// والبيانات نفسها موجودة في قاعدة البيانات كما هي.
class CostVisibility extends ChangeNotifier {
  CostVisibility._();

  static final CostVisibility instance = CostVisibility._();

  /// ✅ رمز الإظهار - المكان الوحيد الذي يُعرّف فيه الرمز.
  static const String unlockCode = '5';

  /// ✅ ما يظهر بدل السعر عندما يكون مخفياً.
  static const String mask = '•••';

  bool _visible = false;

  bool get visible => _visible;

  void setVisible(bool value) {
    if (_visible == value) return;
    _visible = value;
    notifyListeners();
  }

  void toggle() => setVisible(!_visible);

  /// ✅ يرجع true لو الرمز صحيح (ويُظهر الأسعار).
  bool tryUnlock(String code) {
    if (code.trim() != unlockCode) return false;
    setVisible(true);
    return true;
  }
}

/// ✅ نص سعر شراء: يظهر «•••» حتى يُفتح العرض من شاشة المخزن.
class CostText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  const CostText(this.text, {super.key, this.style, this.textAlign});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: CostVisibility.instance,
      builder: (context, _) => Text(
        CostVisibility.instance.visible ? text : CostVisibility.mask,
        style: style,
        textAlign: textAlign,
      ),
    );
  }
}

/// ✅ يبني واجهة تعتمد على حالة إظهار الأسعار (للنصوص المركّبة).
class CostAware extends StatelessWidget {
  final Widget Function(BuildContext context, bool visible) builder;

  const CostAware({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: CostVisibility.instance,
      builder: (context, _) => builder(context, CostVisibility.instance.visible),
    );
  }
}

/// ✅ سعر الشراء كنص جاهز: الرقم عند الإظهار، و«•••» عند الإخفاء.
String costOrMask(String value) =>
    CostVisibility.instance.visible ? value : CostVisibility.mask;
