import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Text on a filled accent chip. The dark theme's accent is light, so white would be unreadable there.
Color onAccent(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? ZHomeColors.of(context).page : Colors.white;
