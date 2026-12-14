import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Honest placeholder for a canonical Control section whose backend contract does not
/// exist yet (see docs/control/CONTROL_IMPLEMENTATION_MATRIX.md, BLOCKED slots).
/// Shows the reason instead of fake data or dead controls; replaced by the real
/// screen when the stage's backend lands.
class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key, required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => ZStateView(
        key: const Key('blocked-state'),
        icon: icon,
        title: title,
        message: body,
      );
}
