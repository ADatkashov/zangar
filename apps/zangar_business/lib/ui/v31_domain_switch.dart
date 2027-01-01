import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

/// The shared domain control in the neutral V3.1 colours; nothing for a user with a single domain.
class V31DomainSwitch extends StatelessWidget {
  const V31DomainSwitch({super.key, this.padding = EdgeInsets.zero});
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final z = ZV31.of(context);
    final c = ZangarColors.of(context);
    final neutral = ZangarColors(
      background: c.background,
      card: z.surface,
      ink: c.ink,
      muted: c.muted,
      outline: c.outline,
      skeleton: c.skeleton,
      primary: z.ink,
      onPrimary: c.onPrimary,
      primaryContainer: z.surfaceAlt,
      onPrimaryContainer: z.ink,
      danger: c.danger,
      onDanger: c.onDanger,
      pending: c.pending,
      confirmed: c.confirmed,
      success: c.success,
      neutral: c.neutral,
    );
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(primary: z.ink),
        extensions: [z, neutral],
      ),
      child: WorkspaceSegments(padding: padding),
    );
  }
}
