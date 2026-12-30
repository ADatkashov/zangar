import 'package:material_ui/material_ui.dart';

import 'home_tokens.dart';

/// Header of a direction's catalog: a tinted back button, the centred title and an optional pill on
/// the right (usually the city). App-neutral.
class ZPageHeader extends StatelessWidget {
  const ZPageHeader({super.key, required this.title, required this.backLabel, required this.onBack, this.trailing, this.backKey = const Key('checkout-back')});
  final Key backKey;
  final String title;
  final String backLabel;
  final VoidCallback onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final side = ZBackButton.side(context);
    final back = ZBackButton(key: null, backKey: backKey, label: backLabel, onBack: onBack);
    return Padding(
      padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(16)),
      // NavigationToolbar needs a bounded height.
      child: SizedBox(height: side, child: NavigationToolbar(
        leading: back,
        middle: Semantics(
          header: true,
          child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(40), weight: FontWeight.w800, color: c.ink)),
        ),
        trailing: trailing,
        middleSpacing: u(16),
      )),
    );
  }
}

/// The V2 back button: a tinted rounded square, never smaller than a tap target.
class ZBackButton extends StatelessWidget {
  const ZBackButton({super.key, required this.label, required this.onBack, this.backKey = const Key('checkout-back')});
  final String label;
  final VoidCallback? onBack;
  final Key backKey;

  static double side(BuildContext context) => context.hpx(96) < 48 ? 48.0 : context.hpx(96);

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final radius = BorderRadius.circular(u(28));
    final size = side(context);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: c.tile,
        borderRadius: radius,
        child: InkWell(
          key: backKey,
          borderRadius: radius,
          onTap: onBack,
          child: SizedBox(width: size, height: size, child: Icon(Icons.arrow_back_rounded, size: u(48), color: c.ink)),
        ),
      ),
    );
  }
}
