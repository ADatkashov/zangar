import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// V3.1 pieces of the company screens (hub, payments, disputes, reviews, profile and settings).

const v31Gutter = 20.0;

/// A pushed screen: the V3.1 back bar, the body and an optional pinned footer.
class V31Page extends StatelessWidget {
  const V31Page({super.key, required this.title, required this.backLabel, required this.body, this.footer, this.textAction, this.onTextAction});
  final String title;
  final String backLabel;
  final Widget body;
  final Widget? footer;
  final String? textAction;
  final VoidCallback? onTextAction;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(children: [
      ZV31AppBar.back(
        title: title,
        backLabel: backLabel,
        onBack: () => Navigator.of(context).maybePop(),
        textAction: textAction,
        onTextAction: onTextAction,
      ),
      Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: body)),
    ]),
    bottomNavigationBar: footer == null
        ? null
        : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(v31Gutter, 8, v31Gutter, 16), child: footer)),
  );
}

/// The 40 px tile that leads a row.
class V31Tile extends StatelessWidget {
  const V31Tile(this.icon, {super.key});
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

/// Initials of up to two words on the soft primary circle.
class V31Avatar extends StatelessWidget {
  const V31Avatar(this.name, {super.key});
  final String name;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final initials = name
        .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => String.fromCharCode(p.runes.first).toUpperCase())
        .join();
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: 20,
        backgroundColor: z.primarySoft,
        child: Text(initials, textScaler: TextScaler.noScaling, style: ZV31Text.bodyStrong.copyWith(color: z.onPrimarySoft)),
      ),
    );
  }
}

/// An outlined figure card: caption, large value, optional hint.
class V31Stat extends StatelessWidget {
  const V31Stat({super.key, required this.label, required this.value, this.hint, this.valueColor, this.onTap, this.valueKey});
  final String label;
  final String value;
  final String? hint;
  final Color? valueColor;
  final VoidCallback? onTap;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(z.radiusControl),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(z.radiusControl), border: Border.all(color: z.divider)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: muted),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(value, key: valueKey, style: ZV31Text.headline.copyWith(color: valueColor ?? z.ink)),
            ),
            if (hint != null) ...[const SizedBox(height: 2), Text(hint!, style: muted)],
          ]),
        ),
      ),
    );
  }
}

/// Two figure cards side by side, equally tall, aligned to the top.
class V31StatPair extends StatelessWidget {
  const V31StatPair(this.first, this.second, {super.key});
  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Expanded(child: first),
    const SizedBox(width: 12),
    Expanded(child: second),
  ]);
}

/// The segmented control: a tinted track and an outlined selected segment. Labels wrap instead of being cut.
class V31Segments extends StatelessWidget {
  const V31Segments({super.key, required this.labels, required this.selected, required this.onSelected, this.keys});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;
  final List<Key>? keys;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      padding: const EdgeInsets.all(0),
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, label) in labels.indexed)
            Expanded(
              child: Semantics(
                selected: i == selected,
                button: true,
                child: InkWell(
                  key: keys?[i],
                  borderRadius: BorderRadius.circular(z.radiusControl),
                  onTap: () => onSelected(i),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    decoration: i == selected
                        ? BoxDecoration(color: z.surface, borderRadius: BorderRadius.circular(z.radiusControl), border: Border.all(color: z.controlBorder))
                        : null,
                    child: Text(label, textAlign: TextAlign.center, style: ZV31Text.captionStrong.copyWith(color: i == selected ? z.ink : z.inkMuted)),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// A section heading.
class V31Heading extends StatelessWidget {
  const V31Heading(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Semantics(header: true, child: Text(text, style: ZV31Text.section.copyWith(color: ZV31.of(context).ink))),
  );
}

/// Label on the left, value on the right; wraps with large text.
class V31Fact extends StatelessWidget {
  const V31Fact(this.label, this.value, {super.key, this.valueKey});
  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 16, runSpacing: 4, children: [
          Text(label, style: ZV31Text.body.copyWith(color: z.inkMuted)),
          Text(value, key: valueKey, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
        ]),
      ),
    );
  }
}

/// Muted explanatory text.
class V31Note extends StatelessWidget {
  const V31Note(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted));
}

/// The caption above a form field.
class V31FieldLabel extends StatelessWidget {
  const V31FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(text, style: ZV31Text.captionStrong.copyWith(color: ZV31.of(context).inkMuted)),
  );
}

/// The V3.1 bottom sheet: drag handle, title with a close button, optional subtitle, then [children].
class V31SheetBody extends StatelessWidget {
  const V31SheetBody({super.key, required this.title, required this.closeLabel, required this.children, this.subtitle, this.closeKey});
  final String title;
  final String closeLabel;
  final Widget? subtitle;
  final Key? closeKey;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 8),
            Semantics(header: true, child: Text(title, style: ZV31Text.title.copyWith(color: z.ink))),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              DefaultTextStyle.merge(style: ZV31Text.caption.copyWith(color: z.inkMuted), child: subtitle!),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        IconButton(
          key: closeKey,
          tooltip: closeLabel,
          onPressed: () => Navigator.of(context).maybePop(),
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, foregroundColor: z.ink),
          icon: const Icon(Icons.close, size: 22),
        ),
      ]),
      ...children,
    ]);
  }
}

/// Opens [child] as a V3.1 sheet that follows the keyboard.
Future<T?> showV31Sheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(v31Gutter, 0, v31Gutter, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: child,
    ),
  ),
);
