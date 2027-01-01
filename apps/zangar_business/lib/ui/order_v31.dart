import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';
import 'v31_work_theme.dart';

/// Parts shared by the V3.1 order screens and sheets.

/// `V3/AppBar` Back for the pushed order flows. Its button carries [backKey], so a flow's cancel stays findable.
class OrderFlowBar extends StatelessWidget {
  const OrderFlowBar({super.key, this.backKey});
  final Key? backKey;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(children: [
          ZV31IconButton(key: backKey, glyph: ZV31Glyph.arrowLeft, label: s['back'], onPressed: () => Navigator.maybePop(context)),
          const SizedBox(width: 4),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(s['incomingHeader'], textAlign: TextAlign.center, style: ZV31Text.subtitle.copyWith(color: ZV31.of(context).ink)),
            ),
          ),
          const SizedBox(width: 52),
        ]),
      ),
    );
  }
}

/// A pushed order flow: the back bar, a scrolling body and the pinned actions, all on the V3.1 work theme.
class OrderFlowScaffold extends StatelessWidget {
  const OrderFlowScaffold({super.key, required this.body, this.footer, this.backKey});
  final Widget body;
  final List<Widget>? footer;
  final Key? backKey;

  @override
  Widget build(BuildContext context) => V31WorkTheme(
    child: Scaffold(
      body: Column(children: [OrderFlowBar(backKey: backKey), Expanded(child: body)]),
      bottomNavigationBar: footer == null
          ? null
          : SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 12 + MediaQuery.viewInsetsOf(context).bottom),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: footer!),
              ),
            ),
    ),
  );
}

/// The 40 px tile that leads a V3.1 order row.
class OrderIconTile extends StatelessWidget {
  const OrderIconTile(this.icon, {super.key});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
      child: Icon(icon, size: 20, color: z.ink),
    );
  }
}

/// A grey block with a small label and the server's own text (comment, reason).
class OrderTextBlock extends StatelessWidget {
  const OrderTextBlock({super.key, this.label, required this.children});
  final String? label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (label != null) ...[
          Text(label!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          const SizedBox(height: 4),
        ],
        ...children,
      ]),
    );
  }
}

/// A heading inside an order screen.
class OrderHeading extends StatelessWidget {
  const OrderHeading(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 4),
    child: Row(children: [
      Expanded(child: Semantics(header: true, child: Text(text, style: ZV31Text.section.copyWith(color: ZV31.of(context).ink)))),
      ?trailing,
    ]),
  );
}

/// The V3.1 confirmation card (BZ-V3-039, BZ-V3-050): title, explanation and the stacked actions.
class OrderDialog extends StatelessWidget {
  const OrderDialog({super.key, required this.title, required this.body, required this.actions});
  final String title;
  final String body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(header: true, child: Text(title, style: ZV31Text.title.copyWith(color: z.ink))),
          const SizedBox(height: 12),
          Text(body, style: ZV31Text.body.copyWith(color: z.inkMuted)),
          const SizedBox(height: 16),
          ...actions,
        ]),
      ),
    );
  }
}

/// The soft red button of an irreversible choice.
ButtonStyle orderDangerStyle(ZV31 z) => FilledButton.styleFrom(backgroundColor: z.dangerBg, foregroundColor: z.dangerFg);

/// A disabled-while-sending button keeps the primary colour, so the spinner reads as progress.
ButtonStyle orderSendingStyle(ZV31 z) => FilledButton.styleFrom(disabledBackgroundColor: z.primary, disabledForegroundColor: z.onPrimary);
