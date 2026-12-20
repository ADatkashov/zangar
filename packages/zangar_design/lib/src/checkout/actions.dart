import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

const _gradientColors = [Color(0xFF4100DF), Color(0xFF692BFF)];

/// Pinned bottom bar for a checkout step: the brand gradient button (same look as the service order button).
class ZCheckoutBar extends StatelessWidget {
  const ZCheckoutBar({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.secondary,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  /// Optional text button under the main one (for example "edit").
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final enabled = onPressed != null && !busy;
    return Container(
      decoration: BoxDecoration(
        color: c.page,
        border: Border(top: BorderSide(color: c.cardBorder, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(u(26), u(26), u(26), u(20)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                button: true,
                enabled: enabled,
                label: label,
                child: Material(
                  color: Colors.transparent,
                  child: Ink(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: enabled
                            ? _gradientColors
                            : [c.dotIdle, c.dotIdle],
                      ),
                      borderRadius: BorderRadius.circular(u(48)),
                    ),
                    child: InkWell(
                      key: const Key('checkout-next'),
                      borderRadius: BorderRadius.circular(u(48)),
                      onTap: enabled ? onPressed : null,
                      child: Container(
                        constraints: BoxConstraints(minHeight: u(92)),
                        padding: EdgeInsets.symmetric(
                          horizontal: u(24),
                          vertical: u(14),
                        ),
                        alignment: Alignment.center,
                        child: busy
                            ? SizedBox(
                                width: u(44),
                                height: u(44),
                                child: const CircularProgressIndicator(
                                  strokeWidth: 3,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                label,
                                textAlign: TextAlign.center,
                                style: zHomeText(
                                  size: u(34),
                                  weight: FontWeight.w800,
                                  color: enabled ? Colors.white : c.hint,
                                  height: 1.2,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
              ?secondary,
            ],
          ),
        ),
      ),
    );
  }
}

/// A soft secondary button ("На главную").
class ZSoftButton extends StatelessWidget {
  const ZSoftButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.buttonKey,
  });
  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(u(48)),
        child: InkWell(
          key: buttonKey,
          borderRadius: BorderRadius.circular(u(48)),
          onTap: onPressed,
          child: Container(
            constraints: BoxConstraints(minHeight: u(92)),
            padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(14)),
            alignment: Alignment.center,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: zHomeText(
                size: u(32),
                weight: FontWeight.w800,
                color: c.ink,
                height: 1.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
