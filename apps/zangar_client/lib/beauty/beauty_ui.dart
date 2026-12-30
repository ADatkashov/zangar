import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/checkout_common.dart' show networkImage;


/// Scaffold of a Beauty screen: reference scale, page colour and safe area.
class BeautyPage extends StatelessWidget {
  const BeautyPage({super.key, required this.builder, this.bottom, this.safeTop = true});
  final Widget Function(BuildContext context) builder;
  final Widget Function(BuildContext context)? bottom;
  final bool safeTop;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    return LayoutBuilder(builder: (context, box) {
      return ZHomeScale(
        unit: ZHomeScale.unitFor(box.maxWidth),
        child: Builder(
          builder: (context) => Scaffold(
            backgroundColor: c.page,
            body: SafeArea(top: safeTop, bottom: false, child: builder(context)),
            bottomNavigationBar: bottom?.call(context),
          ),
        ),
      );
    });
  }
}

/// A white bordered card.
class BeautyCard extends StatelessWidget {
  const BeautyCard({super.key, required this.child, this.onTap, this.selected = false, this.padding});
  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final radius = BorderRadius.circular(u(32));
    return Material(
      color: selected ? c.accentSoft : c.card,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: selected ? c.accent : c.cardBorder, width: selected ? 1.6 : 1)),
      child: InkWell(borderRadius: radius, onTap: onTap, child: Padding(padding: padding ?? EdgeInsets.all(u(24)), child: child)),
    );
  }
}

/// Pill used for filters, times and tags; the selected one is filled.
class BeautyChip extends StatelessWidget {
  const BeautyChip({super.key, required this.label, required this.selected, required this.onTap, this.icon, this.subLabel});
  final String label;
  final String? subLabel;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final on = dark ? c.page : Colors.white;
    final fg = selected ? on : (onTap == null ? c.hint.withValues(alpha: 0.5) : c.ink);
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      // The tap area stays 48 high while the pill itself is as compact as on the reference.
      child: InkWell(
        borderRadius: BorderRadius.circular(u(36)),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Ink(
            decoration: BoxDecoration(color: selected ? c.accent : c.tile, borderRadius: BorderRadius.circular(u(36))),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36, minWidth: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: u(28), vertical: u(8)),
                child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (icon != null) ...[Icon(icon, size: u(32), color: fg), SizedBox(width: u(8))],
                Flexible(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (subLabel != null) Text(subLabel!, style: zHomeText(size: u(22), color: fg, height: 1.2)),
                  Text(label, style: zHomeText(size: u(28), weight: FontWeight.w700, color: fg, height: 1.2)),
                ])),
              ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-width brand button.
class BeautyButton extends StatelessWidget {
  const BeautyButton({super.key, required this.label, required this.onPressed, this.busy = false, this.secondary = false});
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final enabled = onPressed != null && !busy;
    final fg = secondary ? c.accent : (enabled ? Colors.white : c.hint);
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        onTap: enabled ? onPressed : null,
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(minHeight: u(104) < 48 ? 48 : u(104)),
          padding: EdgeInsets.symmetric(horizontal: u(30), vertical: u(14)),
          decoration: BoxDecoration(
            color: secondary ? c.accentSoft : (enabled ? ZHomeColors.primary : c.dotIdle),
            borderRadius: BorderRadius.circular(u(28)),
          ),
          // heightFactor keeps the button at its own height inside a bottom bar.
          child: Center(
            heightFactor: 1,
            child: busy
                ? SizedBox(width: u(40), height: u(40), child: CircularProgressIndicator(strokeWidth: 3, color: secondary ? c.accent : Colors.white))
                : Text(label, textAlign: TextAlign.center, style: zHomeText(size: u(32), weight: FontWeight.w800, color: fg)),
          ),
        ),
      ),
    );
  }
}

/// Loading / empty / error block inside a list.
class BeautyMessage extends StatelessWidget {
  const BeautyMessage({super.key, required this.icon, required this.title, this.body, this.action, this.onAction, this.actionKey});
  final IconData icon;
  final String title;
  final String? body;
  final String? action;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(60), vertical: u(60)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: u(170), height: u(170), decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle), child: Icon(icon, color: c.accent, size: u(84))),
        SizedBox(height: u(28)),
        Text(title, textAlign: TextAlign.center, style: zHomeText(size: u(36), weight: FontWeight.w800, color: c.ink, height: 1.2)),
        if (body != null) ...[SizedBox(height: u(10)), Text(body!, textAlign: TextAlign.center, style: zHomeText(size: u(28), color: c.hint, height: 1.35))],
        if (action != null) ...[SizedBox(height: u(28)), BeautyButton(key: actionKey, label: action!, onPressed: onAction)],
      ]),
    );
  }
}

/// A server photo, or a neutral placeholder with [icon] when the server has none (never a stock picture).
class BeautyPhoto extends StatelessWidget {
  const BeautyPhoto({super.key, required this.url, required this.cacheKey, this.icon = Icons.content_cut_rounded, this.radius = 28, this.width, this.height});
  final String? url;
  final String cacheKey;
  final IconData icon;
  final double radius;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return ClipRRect(
      borderRadius: BorderRadius.circular(u(radius)),
      child: SizedBox(
        width: width,
        height: height,
        child: networkImage(url, cacheKey: cacheKey) ?? ColoredBox(color: c.tile, child: Center(child: Icon(icon, color: c.icon, size: u(64)))),
      ),
    );
  }
}

Widget beautySectionTitle(BuildContext context, String text) {
  final u = context.hpx;
  return Padding(
    padding: EdgeInsets.fromLTRB(u(37), u(28), u(37), u(16)),
    child: Semantics(header: true, child: Text(text, style: zHomeText(size: u(34), weight: FontWeight.w800, color: ZHomeColors.of(context).ink))),
  );
}
