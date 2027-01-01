import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';
import 'v31_icons.dart';
import 'v31_theme.dart';

/// `V3/Checkbox` in a row: a checkbox, or a radio with [radio] (delivery of a choice, payment method). The whole row
/// is the target; a null [onTap] disables it.
class ZV31ChoiceRow extends StatelessWidget {
  const ZV31ChoiceRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
    this.radio = false,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;
  final bool radio;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final on = onTap != null;
    final accent = on ? z.primary : z.disabledInk;
    final mark = Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected && !radio ? accent : z.surface,
        border: Border.all(color: selected ? accent : z.controlBorder, width: selected && radio ? 7 : 2),
        borderRadius: BorderRadius.circular(radio ? 12 : 7),
      ),
      child: selected && !radio ? ZV31Icon(ZV31Glyph.check, size: 18, color: z.onPrimary) : null,
    );
    return MergeSemantics(
      child: Semantics(
        checked: selected,
        enabled: on,
        inMutuallyExclusiveGroup: radio,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(z.radiusControl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                spacing: 12,
                children: [
                  mark,
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(title, style: ZV31Text.subtitle.copyWith(color: on ? z.ink : z.disabledInk)),
                        if (subtitle != null) Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `V3/DayChip`: one day of a day strip. A null [onTap] makes it unavailable.
class ZV31DayChip extends StatelessWidget {
  const ZV31DayChip({super.key, required this.weekday, required this.day, this.selected = false, required this.onTap});

  final String weekday;
  final String day;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return _ZV31Pick(
      selected: selected,
      onTap: onTap,
      radius: z.radiusControl,
      constraints: const BoxConstraints(minWidth: 56, minHeight: 68),
      builder: (ink, muted) => [
        Text(weekday, style: ZV31Text.micro.copyWith(color: muted)),
        Text(day, style: ZV31Text.section.copyWith(color: ink)),
      ],
    );
  }
}

/// `V3/TimeSlot`: a server slot, four per row with a gap of 10. A null [onTap] means it is busy.
class ZV31TimeSlot extends StatelessWidget {
  const ZV31TimeSlot({super.key, required this.time, this.selected = false, required this.onTap});

  final String time;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return _ZV31Pick(
      selected: selected,
      onTap: onTap,
      radius: ZV31.of(context).radiusChip,
      constraints: const BoxConstraints(minWidth: 80, minHeight: 48),
      builder: (ink, _) => [Text(time, style: ZV31Text.label.copyWith(color: ink))],
    );
  }
}

class _ZV31Pick extends StatelessWidget {
  const _ZV31Pick({
    required this.selected,
    required this.onTap,
    required this.radius,
    required this.constraints,
    required this.builder,
  });

  final bool selected;
  final VoidCallback? onTap;
  final double radius;
  final BoxConstraints constraints;
  final List<Widget> Function(Color ink, Color muted) builder;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final on = onTap != null;
    final (Color fill, Color ink, Color muted) = !on
        ? (z.disabledBg, z.disabledInk, z.disabledInk)
        : selected
        ? (z.primary, z.onPrimary, z.onPrimary)
        : (z.surface, z.ink, z.inkMuted);
    final border = BorderRadius.circular(radius);
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: on,
        child: Material(
          color: fill,
          shape: RoundedRectangleBorder(
            borderRadius: border,
            side: on && !selected ? BorderSide(color: z.controlBorder) : BorderSide.none,
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: border,
            child: ConstrainedBox(
              constraints: constraints,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 2,
                  children: builder(ink, muted),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
