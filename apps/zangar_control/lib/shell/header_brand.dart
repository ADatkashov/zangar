import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import 'package:zangar_design/zangar_design.dart';

/// The bell of the Control Design V2 header.
class NotificationsBell extends StatelessWidget {
  const NotificationsBell({super.key, required this.onPressed, this.color});
  final VoidCallback onPressed;

  /// Defaults to the theme primary of the V2 phone header.
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: Strings.of(context)['tabNotifications'],
    onPressed: onPressed,
    icon: ZV31Icon(ZV31Glyph.bell, size: 22, color: color ?? Theme.of(context).colorScheme.primary),
  );
}
