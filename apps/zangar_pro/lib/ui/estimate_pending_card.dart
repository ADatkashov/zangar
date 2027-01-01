import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'pro_kit.dart';
import 'strings.dart';

/// Ref 43: the summary card of an estimate waiting for the customer - title,
/// status pill, sum, the positions behind an expander, the approval steps and
/// the notification note. The mock's estimate number and step times have no
/// contract fields, so they are omitted.
class EstimatePendingCard extends StatefulWidget {
  const EstimatePendingCard({
    super.key,
    required this.estimate,
    required this.details,
  });
  final Estimate estimate;
  final List<Widget> details;

  @override
  State<EstimatePendingCard> createState() => _EstimatePendingCardState();
}

class _EstimatePendingCardState extends State<EstimatePendingCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final e = widget.estimate;
    final rule = Divider(height: 22, color: z.outline.withValues(alpha: 0.5));
    return ZCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                e.title,
                style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: ProPalette.tile(dark),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  s['estPendingPill'],
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: z.primary,
                  ),
                ),
              ),
            ],
          ),
          if (e.note != null && e.note!.isNotEmpty)
            Text(e.note!, style: t.bodyMedium?.copyWith(color: z.muted)),
          rule,
          Text(s['estSumLabel'], style: t.bodySmall?.copyWith(color: z.muted)),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                ProKit.money(e.amountTenge),
                key: const Key('estimate-detail-total'),
                style: TextStyle(
                  fontFamily: zV31FontFamily,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: z.ink,
                ),
              ),
              if (e.lines.isNotEmpty)
                TextButton.icon(
                  key: const Key('estimate-detail-items'),
                  onPressed: () => setState(() => _open = !_open),
                  iconAlignment: IconAlignment.end,
                  icon: Icon(_open ? Icons.expand_less : Icons.expand_more),
                  label: Text(
                    s['estItemsCount'].replaceAll('{n}', '${e.lines.length}'),
                  ),
                  style: TextButton.styleFrom(foregroundColor: z.ink),
                ),
            ],
          ),
          if (_open) ...[const SizedBox(height: ZSpace.sm), ...widget.details],
          rule,
          _Step(Icons.check_circle, s['estStepCreated']),
          _Step(Icons.radio_button_checked, s['estStepSent']),
          _Step(
            Icons.radio_button_unchecked,
            s['estStepDecision'],
            note: s['estStepWaiting'],
          ),
          const SizedBox(height: ZSpace.xs),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: z.skeleton,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: z.primary, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(s['estNotifyNote'], style: t.bodyMedium),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.icon, this.label, {this.note});
  final IconData icon;
  final String label;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: note == null ? z.primary : z.muted, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (note != null)
                  Text(note!, style: t.bodySmall?.copyWith(color: z.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
