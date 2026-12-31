import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'localization/moderation_v31_loc.dart';

/// V3.1 pieces shared by the moderation queues and the review screens (Figma `V3/QueueItem`, `V3/StatusTag`,
/// `V3/SummaryLine`, `V3/FilterChip`, `V3/TimelineItem`).
ZV31 v31Of(BuildContext context) =>
    Theme.of(context).extension<ZV31>() ?? (Theme.of(context).brightness == Brightness.dark ? ZV31.workDark : ZV31.workLight);

/// Three columns need this much width; below it the queue is a list that opens the record on its own page.
bool v31Wide(BuildContext context, BoxConstraints box) => box.maxWidth >= 1040 && MediaQuery.textScalerOf(context).scale(14) <= 18;

enum V31Tone { neutral, primary, success, warning, danger }

(Color fg, Color bg) _tone(ZV31 c, V31Tone tone) => switch (tone) {
  V31Tone.neutral => (c.inkMuted, c.surfaceAlt),
  V31Tone.primary => (c.onPrimarySoft, c.primarySoft),
  V31Tone.success => (c.successFg, c.successBg),
  V31Tone.warning => (c.warningFg, c.warningBg),
  V31Tone.danger => (c.dangerFg, c.dangerBg),
};

/// Tint, icon and word.
class V31Tag extends StatelessWidget {
  const V31Tag({super.key, required this.label, this.tone = V31Tone.neutral, this.icon = Icons.schedule});
  final String label;
  final V31Tone tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = v31Of(context);
    final (fg, bg) = _tone(c, tone);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(c.radiusTag)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Flexible(child: Text(label, style: ZV31Text.microStrong.copyWith(color: fg))),
        ],
      ),
    );
  }
}

/// A bordered column of the workspace.
class V31Pane extends StatelessWidget {
  const V31Pane({super.key, required this.child, this.padding = const EdgeInsets.all(ZSpace.md)});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = v31Of(context);
    return Material(
      color: c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(c.radiusCard),
        side: BorderSide(color: c.divider),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Queue 340, record, context 300.
class V31Workspace extends StatelessWidget {
  const V31Workspace({super.key, required this.queue, required this.detail, required this.side});
  final Widget queue;
  final Widget detail;
  final Widget side;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(ZSpace.lg, 10, ZSpace.lg, ZSpace.lg),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: 340, child: V31Pane(padding: EdgeInsets.zero, child: queue)),
        const SizedBox(width: ZSpace.md),
        Expanded(child: V31Pane(child: detail)),
        const SizedBox(width: ZSpace.md),
        SizedBox(width: 300, child: V31Pane(child: side)),
      ],
    ),
  );
}

/// How long a record has been waiting.
String v31Age(BuildContext context, DateTime since) {
  final l = ModStrings.of(context);
  final d = DateTime.now().difference(since);
  if (d.inDays >= 1) return l.count('ageDays', d.inDays);
  if (d.inHours >= 1) return l.count('ageHours', d.inHours);
  return l.count('ageMinutes', d.inMinutes < 0 ? 0 : d.inMinutes);
}

/// «27 дек.» in the device zone.
String v31Day(BuildContext context, DateTime t) => MaterialLocalizations.of(context).formatShortMonthDay(t.toLocal());

/// «27 дек., 09:15» in the device zone.
String v31Moment(BuildContext context, DateTime t) {
  final l = t.toLocal();
  String p(int n) => n.toString().padLeft(2, '0');
  return '${v31Day(context, l)}, ${p(l.hour)}:${p(l.minute)}';
}

/// One row of a queue.
class V31QueueItem extends StatelessWidget {
  const V31QueueItem({
    super.key,
    required this.overline,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.age,
  });
  final String overline;
  final String title;
  final String subtitle;
  final String? age;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = v31Of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: selected ? c.primarySoft : null,
            border: Border(
              left: BorderSide(color: selected ? c.primary : Colors.transparent, width: 3),
              bottom: BorderSide(color: selected ? c.primary : c.divider),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(13, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(overline, style: ZV31Text.captionStrong.copyWith(color: c.inkMuted))),
                  if (age != null) ...[const SizedBox(width: ZSpace.xs), V31Tag(label: age!)],
                ],
              ),
              const SizedBox(height: 6),
              Text(title, style: ZV31Text.bodyStrong.copyWith(color: c.ink)),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(subtitle, style: ZV31Text.caption.copyWith(color: c.inkMuted)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class V31Heading extends StatelessWidget {
  const V31Heading(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Text(text, style: ZV31Text.subtitle.copyWith(color: v31Of(context).ink)),
    ),
  );
}

/// Label on the left, value on the right; wraps when they do not fit.
class V31Line extends StatelessWidget {
  const V31Line(this.label, this.value, {super.key, this.gap = ZSpace.sm});

  /// Padding above and below the line.
  final double gap;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = v31Of(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: gap),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: ZSpace.md,
        runSpacing: 4,
        children: [
          Text(label, style: ZV31Text.body.copyWith(color: c.inkMuted)),
          Text(value, style: ZV31Text.bodyStrong.copyWith(color: c.ink)),
        ],
      ),
    );
  }
}

/// The 36 px pill of a filter chip.
class V31Pill extends StatelessWidget {
  const V31Pill({super.key, required this.label, this.active = false, this.trailing = Icons.expand_more, this.labelKey});
  final String label;
  final bool active;
  final IconData? trailing;
  final Key? labelKey;

  @override
  Widget build(BuildContext context) {
    final c = v31Of(context);
    final fg = active ? c.onPrimarySoft : c.ink;
    return Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: EdgeInsets.fromLTRB(12, 6, trailing == null ? 12 : 10, 6),
      decoration: BoxDecoration(
        color: active ? c.primarySoft : c.surface,
        border: Border.all(color: active ? c.primary : c.controlBorder),
        borderRadius: BorderRadius.circular(c.radiusChip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(label, key: labelKey, style: ZV31Text.label.copyWith(color: fg))),
          if (trailing != null) ...[const SizedBox(width: 6), Icon(trailing, size: 16, color: fg)],
        ],
      ),
    );
  }
}

/// A pill that is a button, 48 px high for touch.
class V31Chip extends StatelessWidget {
  const V31Chip({super.key, required this.label, required this.onTap, this.active = false, this.trailing});
  final String label;
  final bool active;
  final IconData? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: active,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(v31Of(context).radiusChip),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          widthFactor: 1,
          child: V31Pill(label: label, active: active, trailing: trailing),
        ),
      ),
    ),
  );
}

/// A filter chip with a menu; the first entry clears the filter.
class V31MenuChip extends StatelessWidget {
  const V31MenuChip({
    super.key,
    required this.label,
    required this.values,
    required this.value,
    required this.onChanged,
    this.allLabel,
  });
  final String label;
  final Map<String, String> values;
  final String? value;
  final String? allLabel;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: label,
    // The empty string stands for «all»: a null result would mean the menu was dismissed.
    onSelected: (v) => onChanged(v.isEmpty ? null : v),
    itemBuilder: (_) => [
      if (allLabel != null) PopupMenuItem(value: '', child: Text(allLabel!)),
      for (final e in values.entries) PopupMenuItem(value: e.key, child: Text(e.value)),
    ],
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Center(
        widthFactor: 1,
        child: V31Pill(label: value == null ? label : (values[value] ?? label), active: value != null),
      ),
    ),
  );
}

/// The wrapping row of filter chips above a workspace.
class V31ChipRow extends StatelessWidget {
  const V31ChipRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.sizeOf(context).width < 600 ? ZSpace.md : ZSpace.lg;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, ZSpace.md, side, 0),
      child: Wrap(spacing: ZSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: children),
    );
  }
}

enum V31Step { done, current, upcoming }

class V31TimelineItem extends StatelessWidget {
  const V31TimelineItem({super.key, required this.label, required this.step, this.time, this.note});
  final String label;
  final String? time;
  final String? note;
  final V31Step step;

  @override
  Widget build(BuildContext context) {
    final c = v31Of(context);
    final dot = Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (step) {
          V31Step.done => c.primary,
          V31Step.current => c.primarySoft,
          V31Step.upcoming => null,
        },
        border: step == V31Step.done ? null : Border.all(color: step == V31Step.current ? c.primary : c.controlBorder, width: 2),
      ),
      child: switch (step) {
        V31Step.done => Icon(Icons.check, size: 16, color: c.onPrimary),
        V31Step.current => Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: c.primary)),
        V31Step.upcoming => null,
      },
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          dot,
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: (step == V31Step.current ? ZV31Text.bodyStrong : ZV31Text.body).copyWith(
                    color: step == V31Step.upcoming ? c.inkMuted : c.ink,
                  ),
                ),
                if (note != null) Text(note!, style: ZV31Text.caption.copyWith(color: c.inkMuted)),
              ],
            ),
          ),
          if (time != null) Text(time!, style: ZV31Text.caption.copyWith(color: c.inkMuted)),
        ],
      ),
    );
  }
}

/// A record pane: scrolling content over a fixed block of actions.
class V31Record extends StatelessWidget {
  const V31Record({super.key, required this.children, this.actions = const []});
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
      if (actions.isNotEmpty) ...[
        const Divider(height: ZSpace.lg),
        // Bounded so large text on a short screen scrolls the actions instead of overflowing.
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.42),
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: actions),
          ),
        ),
      ],
    ],
  );
}

/// Buttons of a record are 48 high (the frames' M size).
ButtonStyle v31Button(BuildContext context, {Color? foreground, Color? background, bool outlined = false, double width = 0}) {
  final c = v31Of(context);
  return ButtonStyle(
    minimumSize: WidgetStatePropertyAll(Size(width, 48)),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 20)),
    foregroundColor: foreground == null
        ? null
        : WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? c.disabledInk : foreground),
    backgroundColor: background == null
        ? null
        : WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? c.disabledBg : background),
    side: outlined ? WidgetStatePropertyAll(BorderSide(color: c.controlBorder)) : null,
    shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(c.radiusControl))),
  );
}

/// The page a queue row opens on narrow layouts.
Future<void> v31OpenRecord(BuildContext context, String title, Widget record) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (context) => Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(child: Padding(padding: const EdgeInsets.all(ZSpace.md), child: record)),
    ),
  ),
);
