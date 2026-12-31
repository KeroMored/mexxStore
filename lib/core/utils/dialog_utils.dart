import 'package:flutter/material.dart';

/// ✅ نافذة (Dialog) تملك الـ controllers الخاصة بها طوال حياتها.
///
/// السبب: `await showDialog(...)` يرجع بمجرد بدء الإغلاق، وليس بعد اختفاء
/// النافذة. لو أغلقنا الـ TextEditingController بعد الـ await مباشرةً، فإن
/// حقول النص داخل النافذة تظل تُبنى أثناء أنيميشن الإغلاق وتستخدم controller
/// تم إغلاقه، فيقع الانهيار:
///   "A TextEditingController was used after being disposed"
/// ثم تتوالى أخطاء تفكيك الشجرة (attached / _dependents.isEmpty).
///
/// الحل: نمرّر الـ controllers إلى widget يملكها ويغلقها في dispose الخاص به،
/// أي بعد إزالة النافذة فعلياً من الشجرة.
Future<T?> showOwnedDialog<T>({
  required BuildContext context,
  required List<ChangeNotifier> controllers,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (dialogContext) => _ControllersOwner(
      controllers: controllers,
      child: Builder(builder: builder),
    ),
  );
}

class _ControllersOwner extends StatefulWidget {
  const _ControllersOwner({
    required this.controllers,
    required this.child,
  });

  final List<ChangeNotifier> controllers;
  final Widget child;

  @override
  State<_ControllersOwner> createState() => _ControllersOwnerState();
}

class _ControllersOwnerState extends State<_ControllersOwner> {
  @override
  void dispose() {
    for (final controller in widget.controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
