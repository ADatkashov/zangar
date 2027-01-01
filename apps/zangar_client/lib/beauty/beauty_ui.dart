import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../checkout/checkout_common.dart' show networkImage;

/// Scaffold of a Beauty screen under the V3.1 theme. The reference scale stays for the older blocks.
class BeautyPage extends StatelessWidget {
  const BeautyPage({super.key, required this.builder, this.bottom});
  final Widget Function(BuildContext context) builder;
  final Widget? Function(BuildContext context)? bottom;

  @override
  Widget build(BuildContext context) => AccountTheme(
        builder: (context) => LayoutBuilder(
          builder: (context, box) => ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(
              builder: (context) => Scaffold(
                body: SafeArea(bottom: false, child: builder(context)),
                bottomNavigationBar: bottom?.call(context),
              ),
            ),
          ),
        ),
      );
}

/// V3.1 bar of a pushed Beauty screen.
ZV31AppBar beautyAppBar(BuildContext context, String title, String backLabel, {Key? backKey, String? action, VoidCallback? onAction}) =>
    ZV31AppBar.back(title: title, backLabel: backLabel, onBack: () => Navigator.of(context).maybePop(), textAction: action, onTextAction: onAction);

/// The docked bottom zone with the screen's main action.
class BeautyDock extends StatelessWidget {
  const BeautyDock({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: z.surface, boxShadow: ZV31.dockShadow),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 16),
        child: Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: child),
      ),
    );
  }
}

/// V3.1 card; the selected one is tinted.
class BeautyCard extends StatelessWidget {
  const BeautyCard({super.key, required this.child, this.onTap, this.selected = false, this.padding});
  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusCard);
    return Material(
      color: selected ? z.primarySoft : z.surface,
      borderRadius: radius,
      child: InkWell(borderRadius: radius, onTap: onTap, child: Padding(padding: padding ?? const EdgeInsets.all(16), child: child)),
    );
  }
}

/// V3.1 pill. The default is outlined and tinted when selected (filters, tabs, methods); [filled] is the solid
/// selection of days and times.
class BeautyChip extends StatelessWidget {
  const BeautyChip({super.key, required this.label, required this.selected, required this.onTap, this.subLabel, this.filled = false});
  final String label;
  final String? subLabel;
  final bool selected;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final tile = subLabel != null;
    final fg = onTap == null
        ? z.disabledInk
        : selected
            ? (filled ? z.onPrimary : z.onPrimarySoft)
            : z.ink;
    final bg = selected ? (filled ? z.primary : z.primarySoft) : z.surface;
    final border = selected ? z.primary : (onTap == null ? z.divider : z.controlBorder);
    final radius = BorderRadius.circular(tile ? z.radiusControl : 24);
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          // Keeps a 48 dp touch target around the 40 dp pill.
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Ink(
            decoration: BoxDecoration(color: bg, borderRadius: radius, border: Border.all(color: border)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: tile ? 8 : 14, vertical: 6),
                child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (subLabel != null) Text(subLabel!, style: ZV31Text.micro.copyWith(color: fg)),
                  Text(label, textAlign: TextAlign.center, style: (tile ? ZV31Text.section : ZV31Text.label).copyWith(color: fg)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-width V3.1 button: filled, or outlined when [secondary].
class BeautyButton extends StatelessWidget {
  const BeautyButton({super.key, required this.label, required this.onPressed, this.busy = false, this.secondary = false});
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final run = busy ? null : onPressed;
    final child = busy
        ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 3))
        : Text(label, textAlign: TextAlign.center);
    return SizedBox(
      width: double.infinity,
      child: secondary ? OutlinedButton(onPressed: run, child: child) : FilledButton(onPressed: run, child: child),
    );
  }
}

/// Empty or failed block inside a list, drawn as the shared V3.1 states.
class BeautyMessage extends StatelessWidget {
  const BeautyMessage({super.key, required this.icon, required this.title, this.body, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(color: z.primarySoft, shape: BoxShape.circle),
              child: Icon(icon, color: z.primary, size: 40),
            ),
            Semantics(header: true, child: Text(title, textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink))),
            if (body != null) Text(body!, textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
            if (action != null) BeautyButton(label: action!, onPressed: onAction),
          ]),
        );
      });
}

/// A server photo, or a neutral placeholder with [icon] when the server has none (never a stock picture).
class BeautyPhoto extends StatelessWidget {
  const BeautyPhoto({super.key, required this.url, required this.cacheKey, this.icon = Icons.content_cut_rounded, this.radius, this.width, this.height});
  final String? url;
  final String cacheKey;
  final IconData icon;
  final double? radius;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius ?? z.radiusThumb),
      child: SizedBox(
        width: width,
        height: height,
        child: networkImage(url, cacheKey: cacheKey) ?? ColoredBox(color: z.surfaceAlt, child: Center(child: Icon(icon, color: z.inkMuted, size: 28))),
      ),
    );
  }
}

Widget beautySectionTitle(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Semantics(header: true, child: Text(text, style: ZV31Text.section.copyWith(color: ZV31.of(context).ink))),
    );

/// A quiet tinted note (payment, a lost time).
class BeautyNote extends StatelessWidget {
  const BeautyNote({super.key, required this.text, this.icon = Icons.account_balance_wallet_outlined, this.warning = false});
  final String text;
  final IconData icon;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final fg = warning ? z.warningFg : z.ink;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: warning ? z.warningBg : z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
      child: Row(children: [
        Icon(icon, size: 20, color: warning ? z.warningFg : z.primary),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: ZV31Text.captionStrong.copyWith(color: fg))),
      ]),
    );
  }
}
