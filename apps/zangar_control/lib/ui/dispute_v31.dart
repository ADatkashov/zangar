import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'control_theme.dart';

/// V3.1 building blocks of the disputes and support screens (Figma 127:245697, 127:245945, 127:249290).

/// Content width from which the queue, the record and its context stand side by side (the 1440 frame leaves 1184).
const v31DeskWidth = 1080.0;
const v31QueueWidth = 340.0;
const v31ContextWidth = 300.0;

/// The V3.1 Work theme for a screen shown outside the console theme (nothing changes under it).
Widget v31Scope(Widget Function(BuildContext context) builder) => Builder(
  builder: (context) {
    final theme = Theme.of(context);
    if (theme.extension<ZV31>() != null) return builder(context);
    return Theme(
      data: controlTheme(theme),
      child: Builder(builder: builder),
    );
  },
);

bool v31Desk(BuildContext context, double width) =>
    width >= v31DeskWidth && MediaQuery.textScalerOf(context).scale(16) <= 20;

/// A bordered surface with the card radius: a pane or a table.
class V31Pane extends StatelessWidget {
  const V31Pane({super.key, required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: z.surface, borderRadius: BorderRadius.circular(z.radiusCard)),
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: z.divider),
        borderRadius: BorderRadius.circular(z.radiusCard),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// `V3/FilterChip`: a 36 px pill in a 48 px target. [selected] tints it; [onClear] adds the cross.
class V31Pill extends StatelessWidget {
  const V31Pill({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.onClear,
    this.chevron = false,
    this.clearKey,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final bool chevron;
  final Key? clearKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final fg = selected ? z.onPrimarySoft : z.ink;
    final pill = Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: EdgeInsets.only(left: 12, right: chevron || onClear != null ? 8 : 12, top: 6, bottom: 6),
      decoration: BoxDecoration(
        color: selected ? z.primarySoft : z.surface,
        border: Border.all(color: selected ? z.primary : z.controlBorder),
        borderRadius: BorderRadius.circular(z.radiusChip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(label, style: ZV31Text.label.copyWith(color: fg)),
          ),
          if (onClear != null) ...[
            const SizedBox(width: 6),
            InkWell(
              key: clearKey,
              onTap: onClear,
              child: Icon(Icons.close, size: 16, color: fg),
            ),
          ] else if (chevron) ...[
            const SizedBox(width: 6),
            Icon(Icons.expand_more, size: 16, color: fg),
          ],
        ],
      ),
    );
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(z.radiusChip),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(widthFactor: 1, heightFactor: 1, child: pill),
        ),
      ),
    );
  }
}

/// A pill that opens a menu; items are keyed `<prefix>-<value|all>` like the other console filters.
class V31Menu extends StatelessWidget {
  const V31Menu({
    super.key,
    required this.prefix,
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.onClear,
    this.highlight,
  });
  final String prefix;
  final String label;
  final List<(String?, String)> options;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final VoidCallback? onClear;
  final bool? highlight;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    key: Key('$prefix-menu'),
    tooltip: label,
    initialValue: selected ?? '',
    onSelected: (v) => onSelected(v.isEmpty ? null : v),
    itemBuilder: (_) => [
      for (final (value, text) in options)
        PopupMenuItem(key: Key('$prefix-${value ?? 'all'}'), value: value ?? '', child: Text(text)),
    ],
    child: IgnorePointer(
      ignoring: onClear == null,
      child: V31Pill(
        label: label,
        selected: highlight ?? selected != null,
        chevron: true,
        onClear: onClear,
        clearKey: Key('$prefix-clear'),
      ),
    ),
  );
}

enum V31Tone { neutral, warning, danger, success, primary }

/// `V3/StatusTag`: tint, icon and word.
class V31Tag extends StatelessWidget {
  const V31Tag({super.key, required this.label, required this.icon, this.tone = V31Tone.neutral, this.textKey});
  final String label;
  final IconData icon;
  final V31Tone tone;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final (fg, bg) = switch (tone) {
      V31Tone.warning => (z.warningFg, z.warningBg),
      V31Tone.danger => (z.dangerFg, z.dangerBg),
      V31Tone.success => (z.successFg, z.successBg),
      V31Tone.primary => (z.onPrimarySoft, z.primarySoft),
      V31Tone.neutral => (z.inkMuted, z.surfaceAlt),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(z.radiusTag)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              key: textKey,
              style: ZV31Text.microStrong.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// `V3/QueueItem`: number and tag, subject, context and a value. The selected row is tinted with a primary edge.
class V31QueueItem extends StatelessWidget {
  const V31QueueItem({
    super.key,
    required this.over,
    required this.title,
    required this.under,
    this.value,
    this.tag,
    this.selected = false,
    this.onTap,
  });
  final String over;
  final String title;
  final String under;
  final String? value;
  final Widget? tag;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? z.primarySoft : z.surface,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(selected ? 13 : 16, 12, 16, 12),
            decoration: BoxDecoration(
              border: Border(
                left: selected ? BorderSide(color: z.primary, width: 3) : BorderSide.none,
                bottom: BorderSide(color: selected ? z.primary : z.divider),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(over, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
                      ?tag,
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ZV31Text.bodyStrong.copyWith(color: z.ink),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(under, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                    ),
                    if (value != null) ...[
                      const SizedBox(width: 8),
                      Text(value!, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One message of a thread: author and time over the text on an alternate surface.
class V31Message extends StatelessWidget {
  const V31Message({super.key, required this.author, required this.body, this.bodyKey});
  final String author;
  final String body;
  final Key? bodyKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(author, style: ZV31Text.microStrong.copyWith(color: z.inkMuted)),
          const SizedBox(height: 2),
          Text(
            body,
            key: bodyKey,
            style: ZV31Text.body.copyWith(color: z.ink),
          ),
        ],
      ),
    );
  }
}

/// Heading of a block inside a pane.
class V31Heading extends StatelessWidget {
  const V31Heading(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Semantics(
      header: true,
      child: Text(text, style: ZV31Text.subtitle.copyWith(color: ZV31.of(context).ink)),
    ),
  );
}

/// `V3/SummaryLine`: muted label, strong value.
class V31Line extends StatelessWidget {
  const V31Line(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Text(label, style: ZV31Text.body.copyWith(color: z.inkMuted)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: ZV31Text.bodyStrong.copyWith(color: z.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// `V3/TimelineItem`: done steps carry a check, the current one a dot.
class V31Step extends StatelessWidget {
  const V31Step({super.key, required this.label, required this.done, this.current = false, this.time, this.note});
  final String label;
  final bool done;
  final bool current;
  final String? time;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done
                  ? z.primary
                  : current
                  ? z.primarySoft
                  : z.surface,
              border: Border.all(color: done || current ? z.primary : z.controlBorder, width: 2),
            ),
            child: done
                ? Icon(Icons.check, size: 14, color: z.onPrimary)
                : current
                ? Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: (current ? ZV31Text.bodyStrong : ZV31Text.body).copyWith(color: z.ink)),
                if (time != null) Text(time!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                if (note != null) Text(note!, style: ZV31Text.caption.copyWith(color: z.ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A two-way choice (`V3/Chip`, 40 px in a 48 px target): selected adds border and tint.
class V31Choice extends StatelessWidget {
  const V31Choice({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.dense = false,
  });
  final bool dense;
  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      padding: EdgeInsets.symmetric(horizontal: dense ? 0 : 8, vertical: 10),
      labelPadding: dense ? const EdgeInsets.symmetric(horizontal: 8) : null,
      color: WidgetStatePropertyAll(selected ? z.primarySoft : z.surface),
      labelStyle: ZV31Text.label.copyWith(color: selected ? z.onPrimarySoft : z.ink),
      side: BorderSide(color: selected ? z.primary : z.controlBorder, width: selected ? 1.5 : 1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusChip)),
    );
  }
}

/// A field with its caption above (`V3/Input`).
class V31Field extends StatelessWidget {
  const V31Field({super.key, required this.label, required this.child, this.invalid = false});
  final String label;
  final Widget child;
  final bool invalid;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        style: ZV31Text.captionStrong.copyWith(color: invalid ? ZV31.of(context).dangerFg : ZV31.of(context).inkMuted),
      ),
      const SizedBox(height: 8),
      child,
    ],
  );
}
