import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Pieces shared by the V3.1 price, completion and payment screens of Pro.

/// The tinted notice with an icon: a bold [title] (optional) over [body].
class ZNotice extends StatelessWidget {
  const ZNotice({super.key, this.title, this.body, this.tone = ZV31Tone.neutral});
  final String? title;
  final String? body;
  final ZV31Tone tone;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final (bg, fg, glyph) = switch (tone) {
      ZV31Tone.neutral => (z.surfaceAlt, z.ink, ZV31Glyph.info),
      ZV31Tone.info => (z.primarySoft, z.onPrimarySoft, ZV31Glyph.info),
      ZV31Tone.success => (z.successBg, z.successFg, ZV31Glyph.checkCircle),
      ZV31Tone.warning => (z.warningBg, z.warningFg, ZV31Glyph.info),
      ZV31Tone.danger => (z.dangerBg, z.dangerFg, ZV31Glyph.errorCircle),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(z.radiusControl)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (tone == ZV31Tone.warning) // the shared glyph set has no warning triangle
            Icon(Icons.warning_amber_outlined, size: 20, color: fg)
          else
            ZV31Icon(glyph, size: 20, color: tone == ZV31Tone.neutral ? z.primary : fg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) Text(title!, style: ZV31Text.captionStrong.copyWith(color: fg)),
                if (body != null) Text(body!, style: ZV31Text.caption.copyWith(color: fg)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The large amount under a status tag. It shrinks rather than breaking the number from its «₸».
class BigAmount extends StatelessWidget {
  const BigAmount(this.value, {super.key, this.size = 36});
  final String value;
  final double size;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(value, maxLines: 1, style: ZV31Text.headline.copyWith(fontSize: size, color: ZV31.of(context).ink)),
  );
}

/// «Работы ........ 8 000 ₸»; [strong] is the total line. The value drops below the label when both do not fit.
class AmountRow extends StatelessWidget {
  const AmountRow(this.label, this.value, {super.key, this.strong = false, this.valueKey});
  final String label;
  final String value;
  final bool strong;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Text(label, style: strong ? ZV31Text.subtitle.copyWith(color: z.ink) : ZV31Text.body.copyWith(color: z.inkMuted)),
          Text(value, key: valueKey, style: (strong ? ZV31Text.title : ZV31Text.bodyStrong).copyWith(color: z.ink)),
        ],
      ),
    );
  }
}

/// A screen whose [actions] stay docked; at large text they end the scrolled content instead, so the content keeps
/// its room.
class DockedScaffold extends StatelessWidget {
  const DockedScaffold({super.key, required this.appBar, required this.children, this.actions = const [], this.listKey});
  final PreferredSizeWidget appBar;
  final List<Widget> children;
  final List<Widget> actions;
  final Key? listKey;

  @override
  Widget build(BuildContext context) {
    final docked = actions.isNotEmpty && MediaQuery.textScalerOf(context).scale(1) <= 1.3;
    final block = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: actions,
    );
    return Scaffold(
      appBar: appBar,
      body: ListView(
        key: listKey,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        children: [
          ...children,
          if (actions.isNotEmpty && !docked) ...[const SizedBox(height: 16), block],
        ],
      ),
      bottomNavigationBar: docked
          ? SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: block))
          : null,
    );
  }
}

/// The soft filled look of secondary actions («Добавить позицию»); [danger] for destructive ones.
ButtonStyle softButton(BuildContext context, {bool danger = false}) {
  final z = ZV31.of(context);
  return FilledButton.styleFrom(
    backgroundColor: danger ? z.dangerBg : z.primarySoft,
    foregroundColor: danger ? z.dangerFg : z.onPrimarySoft,
  );
}
