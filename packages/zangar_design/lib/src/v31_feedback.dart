import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';
import 'v31_cards.dart';
import 'v31_icons.dart';
import 'v31_theme.dart';

/// `V3/Banner`: an inline notice, offline or error strip. Tones: [ZV31Tone.info], `warning` (offline) and `danger`.
class ZV31Banner extends StatelessWidget {
  const ZV31Banner({super.key, required this.text, this.title, this.tone = ZV31Tone.info, this.glyph})
    : assert(tone == ZV31Tone.info || tone == ZV31Tone.warning || tone == ZV31Tone.danger);

  final String text;
  final String? title;
  final ZV31Tone tone;

  /// Replaces the icon of the tone: info, wifi-off or error.
  final ZV31Glyph? glyph;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final (bg, fg, icon) = switch (tone) {
      ZV31Tone.warning => (z.warningBg, z.warningFg, ZV31Glyph.wifiOff),
      ZV31Tone.danger => (z.dangerBg, z.dangerFg, ZV31Glyph.errorCircle),
      _ => (z.primarySoft, z.onPrimarySoft, ZV31Glyph.info),
    };
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(z.radiusControl)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            ZV31Icon(glyph ?? icon, size: 20, color: fg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  if (title != null) Text(title!, style: ZV31Text.captionStrong.copyWith(color: fg)),
                  Text(text, style: ZV31Text.caption.copyWith(color: fg)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum ZV31StepState { done, current, next }

/// `V3/TimelineItem`: one step of an order's progress.
class ZV31TimelineItem extends StatelessWidget {
  const ZV31TimelineItem({super.key, required this.title, required this.state, this.time, this.stateLabel});

  final String title;
  final ZV31StepState state;
  final String? time;

  /// What the marker stands for, for screen readers, such as `Выполнено`.
  final String? stateLabel;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final marker = Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (state) {
          ZV31StepState.done => z.primary,
          ZV31StepState.current => z.primarySoft,
          ZV31StepState.next => null,
        },
        border: switch (state) {
          ZV31StepState.done => null,
          ZV31StepState.current => Border.all(color: z.primary, width: 2),
          ZV31StepState.next => Border.all(color: z.controlBorder, width: 2),
        },
      ),
      child: switch (state) {
        ZV31StepState.done => ZV31Icon(ZV31Glyph.check, size: 16, color: z.onPrimary),
        ZV31StepState.current => SizedBox.square(
          dimension: 8,
          child: DecoratedBox(
            decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
          ),
        ),
        ZV31StepState.next => null,
      },
    );
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          spacing: 12,
          children: [
            Semantics(label: stateLabel, child: marker),
            Expanded(
              child: Text(
                title,
                style: (state == ZV31StepState.current ? ZV31Text.bodyStrong : ZV31Text.body).copyWith(
                  color: state == ZV31StepState.next ? z.inkMuted : z.ink,
                ),
              ),
            ),
            if (time != null) Text(time!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ],
        ),
      ),
    );
  }
}

/// `V3/KPI`: a metric tile that may work as a filter. Show only numbers the API returns.
class ZV31Kpi extends StatelessWidget {
  const ZV31Kpi({
    super.key,
    required this.label,
    required this.value,
    this.note,
    this.tone = ZV31Tone.neutral,
    this.onTap,
  });

  final String label;
  final String value;
  final String? note;

  /// Colours the value: neutral, warning, danger or success.
  final ZV31Tone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final color = switch (tone) {
      ZV31Tone.warning => z.warningFg,
      ZV31Tone.danger => z.dangerFg,
      ZV31Tone.success => z.successFg,
      _ => z.ink,
    };
    final radius = BorderRadius.circular(z.radiusCard);
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: Material(
          color: z.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: z.divider),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(label, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                  Text(value, style: ZV31Text.headline.copyWith(color: color)),
                  if (note != null) Text(note!, style: ZV31Text.micro.copyWith(color: z.inkMuted)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
