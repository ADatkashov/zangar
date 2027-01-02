import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'specialist_presentation.dart';
import 'v31_work_theme.dart';

/// Shared pieces of the V3.1 team screens (BZ-V3-070..081).

/// A pushed team screen: back bar with a centred title, the content and the pinned actions.
/// [builder] runs under the work theme, so it may read [ZV31].
class TeamPage extends StatelessWidget {
  const TeamPage({super.key, required this.title, required this.builder, this.bottom, this.trailing});
  final String title;
  final WidgetBuilder builder;
  final WidgetBuilder? bottom;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => V31WorkTheme(
    child: Builder(
      builder: (context) {
        final z = ZV31.of(context);
        return Scaffold(
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      ZV31IconButton(
                        key: const Key('biz-back'),
                        glyph: ZV31Glyph.arrowLeft,
                        label: MaterialLocalizations.of(context).backButtonTooltip,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(title, textAlign: TextAlign.center, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                        ),
                      ),
                      const SizedBox(width: 4),
                      trailing ?? const SizedBox(width: 48),
                    ],
                  ),
                ),
                Expanded(child: builder(context)),
                if (bottom != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .45),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      child: Builder(builder: bottom!),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Initials in a soft circle; team members have no photo in the contract.
class TeamAvatar extends StatelessWidget {
  const TeamAvatar({super.key, required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: z.primarySoft, shape: BoxShape.circle),
      child: ExcludeSemantics(
        child: Text(specialistInitials(name), textScaler: TextScaler.noScaling, style: ZV31Text.captionStrong.copyWith(color: z.onPrimarySoft)),
      ),
    );
  }
}

/// Avatar with the person's name and the lines under it.
class TeamPersonHeader extends StatelessWidget {
  const TeamPersonHeader({super.key, required this.name, this.nameKey, this.lines = const []});
  final String name;
  final Key? nameKey;
  final List<Widget> lines;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Row(
      children: [
        TeamAvatar(name: name),
        const SizedBox(width: 12),
        Expanded(
          child: DefaultTextStyle.merge(
            style: ZV31Text.caption.copyWith(color: z.inkMuted),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, key: nameKey, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                ...lines,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Facts on one line, separated by dots and wrapping when they do not fit.
class TeamFacts extends StatelessWidget {
  const TeamFacts(this.facts, {super.key});
  final List<Widget> facts;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    children: [
      for (final (i, fact) in facts.indexed) ...[if (i > 0) const ExcludeSemantics(child: Text('·')), fact],
    ],
  );
}

enum TeamTone { success, info, warning, neutral }

/// Small state tag (`V3/Tag`). The label names the state, so colour never carries it alone.
class TeamTag extends StatelessWidget {
  const TeamTag(this.label, {super.key, this.labelKey, required this.tone});
  final String label;
  final Key? labelKey;
  final TeamTone tone;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final (fg, bg, icon) = switch (tone) {
      TeamTone.success => (z.successFg, z.successBg, Icons.check_circle_outline),
      TeamTone.info => (z.onPrimarySoft, z.primarySoft, Icons.info_outline),
      TeamTone.warning => (z.warningFg, z.warningBg, Icons.schedule),
      TeamTone.neutral => (z.inkMuted, z.surfaceAlt, Icons.remove_circle_outline),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(z.radiusTag)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Flexible(child: Text(label, key: labelKey, style: ZV31Text.microStrong.copyWith(color: fg))),
        ],
      ),
    );
  }
}

/// Outlined filter chip with a 48 px touch target.
class TeamChip extends StatelessWidget {
  const TeamChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(z.radiusChip),
      side: BorderSide(color: selected ? z.primary : z.controlBorder, width: selected ? 1.6 : 1),
    );
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? z.primarySoft : z.surface,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Text(label, style: ZV31Text.label.copyWith(color: selected ? z.onPrimarySoft : z.ink)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Segmented switch on a soft track.
class TeamSegments extends StatelessWidget {
  const TeamSegments({super.key, required this.labels, required this.keys, required this.selected, required this.onSelected, this.labelKeys});
  final List<String> labels;
  final List<Key> keys;
  final List<Key>? labelKeys;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
      child: Row(
        children: [
          for (final (i, label) in labels.indexed)
            Expanded(
              child: Semantics(
                selected: i == selected,
                button: true,
                child: Material(
                  color: i == selected ? z.surface : Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(z.radiusControl),
                    side: i == selected ? BorderSide(color: z.controlBorder) : BorderSide.none,
                  ),
                  child: InkWell(
                    key: keys[i],
                    borderRadius: BorderRadius.circular(z.radiusControl),
                    onTap: () => onSelected(i),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(label, key: labelKeys?[i], style: ZV31Text.label.copyWith(color: i == selected ? z.ink : z.inkMuted)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Outlined figure card: what it is, the value and an optional note.
class TeamMetric extends StatelessWidget {
  const TeamMetric({super.key, required this.label, required this.value, this.note, this.valueKey});
  final String label;
  final String value;
  final String? note;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: z.surface,
        borderRadius: BorderRadius.circular(z.radiusCard),
        border: Border.all(color: z.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            // One line: the row's intrinsic height would otherwise be measured on a wrapped amount.
            child: Text(value, key: valueKey, maxLines: 1, softWrap: false, style: ZV31Text.headline.copyWith(color: z.ink)),
          ),
          if (note != null) ...[const SizedBox(height: 2), Text(note!, style: ZV31Text.micro.copyWith(color: z.inkMuted))],
        ],
      ),
    );
  }
}

/// Equal-height metric cards side by side.
class TeamMetricRow extends StatelessWidget {
  const TeamMetricRow(this.cards, {super.key});
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, card) in cards.indexed) ...[if (i > 0) const SizedBox(width: 12), Expanded(child: card)],
      ],
    ),
  );
}

/// The 40 px tile that leads a list row.
class TeamIconTile extends StatelessWidget {
  const TeamIconTile(this.icon, {super.key});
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

/// A labelled form field: the muted caption above the control.
class TeamField extends StatelessWidget {
  const TeamField({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: ZV31Text.captionStrong.copyWith(color: ZV31.of(context).inkMuted)),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );
}
