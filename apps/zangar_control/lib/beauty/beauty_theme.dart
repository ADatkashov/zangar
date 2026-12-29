import 'package:material_ui/material_ui.dart';

/// Buttons on the Beauty pages keep their own width: the design system's ones fill it, which on a desktop console
/// turns every action into a full-width bar. A layout that stretches them still does.
class BeautyTheme extends StatelessWidget {
  const BeautyTheme({super.key, required this.child});
  final Widget child;

  static const _compact = WidgetStatePropertyAll(Size(64, 44));

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        filledButtonTheme: FilledButtonThemeData(style: base.filledButtonTheme.style?.copyWith(minimumSize: _compact)),
        outlinedButtonTheme: OutlinedButtonThemeData(style: base.outlinedButtonTheme.style?.copyWith(minimumSize: _compact)),
      ),
      child: Material(color: base.scaffoldBackgroundColor, child: child),
    );
  }
}
