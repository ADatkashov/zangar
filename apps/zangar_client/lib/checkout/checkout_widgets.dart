import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

export 'checkout_fields.dart';

/// App-side V3.1 blocks of the checkout (frames 127:103356). Page: back bar, scrolling body, docked action.
class CheckoutPage extends StatelessWidget {
  const CheckoutPage({super.key, required this.pageKey, required this.title, required this.children, required this.bar, this.top, this.scrollController, this.physics});
  final Key pageKey;
  final String title;
  final List<Widget> children;
  final Widget bar;

  /// Full-width block between the app bar and the body (the address map).
  final Widget? top;
  final ScrollController? scrollController;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) => Scaffold(
        key: pageKey,
        body: Column(children: [
          CheckoutAppBar(title: title),
          Expanded(
            // All blocks are built (not a lazy list): errors, the counter and the keys of the flow stay reachable.
            child: SingleChildScrollView(
              controller: scrollController,
              physics: physics,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ?top,
                for (final child in children) Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: child),
              ]),
            ),
          ),
          bar,
        ]),
      );
}

/// `V3/AppBar` back type, with the checkout's `checkout-back` key.
class CheckoutAppBar extends StatelessWidget {
  const CheckoutAppBar({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return SafeArea(
      bottom: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(children: [
            IconButton(
              key: const Key('checkout-back'),
              tooltip: Strings.of(context)['detailsBack'],
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              onPressed: () => Navigator.of(context).maybePop(),
              icon: ZV31Icon(ZV31Glyph.arrowLeft, size: 24, color: z.ink),
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.4, child: Text(title, textAlign: TextAlign.center, style: ZV31Text.subtitle.copyWith(color: z.ink))),
              ),
            ),
            const SizedBox(width: 48),
          ]),
        ),
      ),
    );
  }
}

/// `V3/PriceBar`: the price and what it stands for on the left, the primary action on the right (stacked for large text).
class CheckoutPriceBar extends StatelessWidget {
  const CheckoutPriceBar({super.key, required this.label, required this.onPressed, this.price, this.caption, this.busy = false});
  final String label;
  final VoidCallback? onPressed;
  final String? price;
  final String? caption;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final stacked = MediaQuery.textScalerOf(context).scale(10) > 13 || price == null;
    final button = FilledButton(
      key: const Key('checkout-next'),
      onPressed: busy ? null : onPressed,
      child: busy
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: z.disabledInk)),
              const SizedBox(width: 10),
              Flexible(child: Text(label, textAlign: TextAlign.center)),
            ])
          : Text(label, textAlign: TextAlign.center),
    );
    final info = price == null
        ? null
        : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(price!, style: ZV31Text.subtitle.copyWith(color: z.ink)),
            if (caption != null) Text(caption!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ]);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: z.surface,
        boxShadow: [BoxShadow(color: ZV31.clientLight.ink.withValues(alpha: 0.07), offset: const Offset(0, -6), blurRadius: 20, spreadRadius: -6)],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: stacked
              ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (info != null) ...[info, const SizedBox(height: 8)],
                  button,
                ])
              // The price keeps 120 px (V3/PriceBar); a long button label wraps in what is left.
              : LayoutBuilder(
                  builder: (context, box) => Row(children: [
                    Expanded(child: info!),
                    const SizedBox(width: 12),
                    ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth - 132), child: button),
                  ]),
                ),
        ),
      ),
    );
  }
}

/// `V3/SectionHeader`, with an optional text action.
class CheckoutSection extends StatelessWidget {
  const CheckoutSection(this.title, {super.key, this.titleKey, this.hint, this.action, this.actionKey, this.onAction});
  final String title;
  final Key? titleKey;
  final String? hint;
  final String? action;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: title),
                  if (hint != null) TextSpan(text: ' $hint', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ]),
                key: titleKey,
                style: ZV31Text.section.copyWith(color: z.ink),
              ),
            ),
          ),
          if (action != null) ConstrainedBox(constraints: const BoxConstraints(maxWidth: 160), child: TextButton(key: actionKey, onPressed: onAction, child: Text(action!, textAlign: TextAlign.end, style: ZV31Text.bodyStrong.copyWith(color: z.primary)))),
        ]),
      ),
    );
  }
}

/// The service being ordered: 56 px photo, title, "master · price" and the real rating.
class CheckoutServiceRow extends StatelessWidget {
  const CheckoutServiceRow({super.key, required this.title, required this.price, this.master = '', this.summary, this.rating, this.image});
  final String title;
  final String price;
  final String master;
  final String? summary;
  final String? rating;
  final Widget? image;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(z.radiusThumb),
          child: SizedBox(width: 56, height: 56, child: ColoredBox(color: z.surfaceAlt, child: image)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, key: const Key('checkout-service-title'), style: ZV31Text.subtitle.copyWith(color: z.ink)),
            if (summary != null && summary!.isNotEmpty) Text(summary!, key: const Key('checkout-service-subtitle'), style: muted),
            Text([if (master.isNotEmpty) master, price].join(' · '), key: const Key('checkout-service-price'), style: muted),
            if (rating != null)
              Text.rich(
                TextSpan(children: [WidgetSpan(alignment: PlaceholderAlignment.middle, child: Icon(Icons.star_rounded, size: 14, color: z.warningFg)), TextSpan(text: ' $rating')]),
                style: muted,
              ),
          ]),
        ),
      ]),
    );
  }
}
