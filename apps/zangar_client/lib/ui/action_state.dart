import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// `V3/State/Empty|Error|Offline` with a keyed button (the shared `ZV31State` takes no key). The frames'
/// illustrations are not in the app: a glyph stands in.
class ActionState extends StatelessWidget {
  const ActionState({super.key, required this.glyph, required this.title, this.body, required this.action, required this.actionKey, required this.onAction, this.primary = false});
  final ZV31Glyph glyph;
  final String title;
  final String? body;
  final String action;
  final Key actionKey;
  final VoidCallback onAction;

  /// A filled button (signing in); a retry is outlined.
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    const size = Size(220, 48);
    final label = Text(action, textAlign: TextAlign.center);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
        Container(
          width: 112,
          height: 112,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: z.primarySoft, shape: BoxShape.circle),
          child: ZV31Icon(glyph, size: 48, color: z.primary),
        ),
        const SizedBox(height: 12),
        Semantics(header: true, child: Text(title, textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink))),
        if (body != null) Text(body!, textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
        primary
            ? FilledButton(key: actionKey, onPressed: onAction, style: FilledButton.styleFrom(minimumSize: size), child: label)
            : OutlinedButton(key: actionKey, onPressed: onAction, style: OutlinedButton.styleFrom(minimumSize: size), child: label),
      ]),
    );
  }
}
