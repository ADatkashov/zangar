import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_strings.dart';

/// Figma V3.1 blocks of the salon frames that the design package does not have yet.

/// One status system: the server status as a tint, icon and word.
ZV31StatusTag salonTag(BuildContext context, String status) => ZV31StatusTag(
      BeautyStrings.of(context)['s_$status'],
      tone: switch (status) {
        'pending' => ZV31Tone.warning,
        'confirmed' || 'assigned' || 'accepted' || 'in_progress' => ZV31Tone.info,
        'completed' => ZV31Tone.success,
        _ => ZV31Tone.neutral,
      },
    );

/// Outlined choice chips; the chosen one is tinted. Wraps, so long words never hide off screen.
class SalonChips extends StatelessWidget {
  const SalonChips({super.key, required this.labels, required this.selected, required this.onSelected, this.keys});
  final List<String> labels;
  final Set<int> selected;
  final ValueChanged<int> onSelected;

  /// `pill-$i` when the screen does not name them.
  final List<Key>? keys;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (i, label) in labels.indexed)
          SalonChip(key: keys?[i] ?? Key('pill-$i'), label: label, selected: selected.contains(i), onTap: () => onSelected(i)),
      ]);
}

class SalonChip extends StatelessWidget {
  const SalonChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusControl);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? z.primarySoft : z.surface,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: selected ? z.primary : z.controlBorder)),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(label, style: ZV31Text.label.copyWith(color: selected ? z.onPrimarySoft : z.ink)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A section heading, optionally with a link on the right.
class SalonSection extends StatelessWidget {
  const SalonSection(this.title, {super.key, this.link, this.onLink, this.linkKey});
  final String title;
  final String? link;
  final VoidCallback? onLink;
  final Key? linkKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [
        Expanded(child: Text(title, style: ZV31Text.section.copyWith(color: z.ink))),
        if (link != null)
          TextButton(key: linkKey, onPressed: onLink, child: Text(link!, style: ZV31Text.label.copyWith(color: z.primary))),
      ]),
    );
  }
}

/// A round tile with up to two initials.
class SalonInitials extends StatelessWidget {
  const SalonInitials(this.name, {super.key});
  final String name;

  static String of(String name) {
    // Quotes of a salon name are not initials.
    final words = name.replaceAll(RegExp('[«»"\'()]'), ' ').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '?';
    final first = words.first.characters;
    return first.take(words.length == 1 ? 2 : 1).toString().toUpperCase() +
        (words.length == 1 ? '' : words[1].characters.first.toUpperCase());
  }

  @override
  Widget build(BuildContext context) => ZV31Avatar(initials: of(name));
}

/// A row of a plain list: hairline below, as in the salon frames.
class SalonDivided extends StatelessWidget {
  const SalonDivided(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, child) in children.indexed) ...[if (i > 0) const Divider(), child],
      ]);
}

/// A label over an input.
class SalonLabeled extends StatelessWidget {
  const SalonLabeled(this.label, this.child, {super.key});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(label, style: ZV31Text.captionStrong.copyWith(color: ZV31.of(context).inkMuted)),
        ),
        Semantics(label: label, child: child),
      ]);
}

/// The title, subtitle and close button of a bottom sheet.
class SalonSheetTitle extends StatelessWidget {
  const SalonSheetTitle(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(title, style: ZV31Text.title.copyWith(color: z.ink))),
          if (subtitle != null) Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ]),
      ),
      Material(
        color: z.surfaceAlt,
        shape: const CircleBorder(),
        child: ZV31IconButton(
          key: const Key('sheet-close'),
          glyph: ZV31Glyph.close,
          label: MaterialLocalizations.of(context).closeButtonLabel,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
    ]);
  }
}

/// Every salon bottom sheet: drag handle, safe area, keyboard padding.
Future<T?> showSalonSheet<T>(BuildContext context, {required WidgetBuilder builder}) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: builder(context),
      ),
    );

/// A person's photo, or initials while there is none.
class SalonPerson extends StatelessWidget {
  const SalonPerson(this.name, {super.key, this.photoUrl});
  final String name;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final url = photoUrl;
    if (url == null) return SalonInitials(name);
    return Stack(children: [
      SalonInitials(name),
      Positioned.fill(
        child: ClipOval(child: Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox())),
      ),
    ]);
  }
}

/// The square icon tile of a list row, for glyphs the design system does not have.
class SalonIconTile extends StatelessWidget {
  const SalonIconTile(this.icon, {super.key});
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

/// Title and hint with a switch on the right.
class SalonSwitchRow extends StatelessWidget {
  const SalonSwitchRow(
      {super.key, required this.title, this.subtitle, required this.value, required this.onChanged, this.switchKey, this.onTap});
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Key? switchKey;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return MergeSemantics(
      child: InkWell(
        onTap: onTap ?? () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                if (subtitle != null) Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ]),
            ),
            const SizedBox(width: 12),
            Switch(key: switchKey, value: value, onChanged: onChanged),
          ]),
        ),
      ),
    );
  }
}

/// One number in an outlined card.
class SalonStat extends StatelessWidget {
  const SalonStat(this.label, this.value, {super.key, this.note, this.warn = false, this.valueKey});
  final String label;
  final String value;
  final String? note;
  final bool warn;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(border: Border.all(color: z.divider), borderRadius: BorderRadius.circular(z.radiusCard)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: muted),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, key: valueKey, style: ZV31Text.headline.copyWith(color: warn ? z.warningFg : z.ink)),
          ),
          if (note != null) Text(note!, style: muted),
        ]),
      ),
    );
  }
}

/// Stat cards two in a row; an odd last one takes the whole width.
class SalonStats extends StatelessWidget {
  const SalonStats(this.stats, {super.key});
  final List<Widget> stats;

  @override
  Widget build(BuildContext context) => Column(spacing: 12, children: [
        for (var i = 0; i < stats.length; i += 2)
          Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
            Expanded(child: stats[i]),
            if (i + 1 < stats.length) Expanded(child: stats[i + 1]),
          ]),
      ]);
}

/// The segmented period control; segments are keyed for tests.
class SalonSegments extends StatelessWidget {
  const SalonSegments({super.key, required this.labels, required this.selected, required this.onSelected});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusControl);
    return Material(
      color: z.surfaceAlt,
      borderRadius: radius,
      child: Row(children: [
        for (final (i, label) in labels.indexed)
          Expanded(
            child: Semantics(
              selected: i == selected,
              button: true,
              child: InkWell(
                key: Key('segment-$i'),
                borderRadius: radius,
                onTap: () => onSelected(i),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: i == selected
                      ? BoxDecoration(color: z.surface, borderRadius: radius, border: Border.all(color: z.controlBorder))
                      : null,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label,
                        style: ZV31Text.captionStrong.copyWith(color: i == selected ? z.ink : z.inkMuted)),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
