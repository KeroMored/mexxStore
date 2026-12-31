import 'package:flutter/material.dart';
import '../utils/dialog_utils.dart';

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

/// ✅ يطلب رمز العرض في نافذة صغيرة. يرجع true لو الأسعار بقت ظاهرة.
/// يُستخدم من زرار العين في المخزن ومن حقل سعر الشراء في دايلوج المنتج.
Future<bool> requestCostUnlock(BuildContext context) async {
  if (CostVisibility.instance.visible) return true;

  final controller = TextEditingController();
  final code = await showOwnedDialog<String>(
    context: context,
    controllers: [controller],
    builder: (ctx) => AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.visibility_outlined, color: Color(0xFFE04B4F)),
          SizedBox(width: 8),
          Text('عرض أسعار الشراء'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'أدخل الرمز لعرض أسعار الشراء في التطبيق.',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            autofocus: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'الرمز',
              prefixIcon: Icon(Icons.vpn_key_outlined),
            ),
            onSubmitted: (value) => Navigator.of(ctx).pop(value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop(controller.text),
          child: const Text('عرض'),
        ),
      ],
    ),
  );

  if (code == null) return false;

  if (!CostVisibility.instance.tryUnlock(code)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('الرمز غير صحيح'),
          backgroundColor: Color(0xFFB42318),
        ),
      );
    }
    return false;
  }

  return true;
}

/// ✅ سعر الشراء كنص جاهز: الرقم عند الإظهار، و«•••» عند الإخفاء.
String costOrMask(String value) =>
    CostVisibility.instance.visible ? value : CostVisibility.mask;
