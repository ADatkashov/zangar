import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

/// Pinned bottom bar with the purple gradient order button. [onPressed] null shows the disabled state.
class ZServiceOrderBar extends StatelessWidget {
  const ZServiceOrderBar({super.key, required this.label, required this.onPressed, this.busy = false});
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final enabled = onPressed != null && !busy;
    final colors = enabled ? const [Color(0xFF4100DF), Color(0xFF692BFF)] : [c.dotIdle, c.dotIdle]; // the brand violet of the selected catalog chip
    return Container(
      decoration: BoxDecoration(
        color: c.page,
        border: Border(top: BorderSide(color: c.cardBorder, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(u(26), u(28), u(26), u(22)),
          child: Semantics(
            button: true,
            enabled: enabled,
            label: label,
            child: Material(
              color: Colors.transparent,
              child: Ink(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [colors.first, colors.last]),
                  borderRadius: BorderRadius.circular(u(48)),
                ),
                child: InkWell(
                  key: const Key('order-button'),
                  borderRadius: BorderRadius.circular(u(48)),
                  onTap: enabled ? onPressed : null,
                  child: Container(
                    constraints: BoxConstraints(minHeight: u(96)),
                    padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(14)),
                    alignment: Alignment.center,
                    child: busy
                        ? SizedBox(
                            width: u(44),
                            height: u(44),
                            child: const CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                          )
                        : Text(
                            label,
                            textAlign: TextAlign.center,
                            style: zHomeText(size: u(34), weight: FontWeight.w800, color: enabled ? Colors.white : c.hint, height: 1.2),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
