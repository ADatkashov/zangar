import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';

/// One row of the disputes list (ref 64): order number title, status badge top-right,
/// reason, date with year, trailing chevron. Wraps instead of truncating at large text scales.
class DisputeListCard extends StatelessWidget {
  const DisputeListCard({
    super.key,
    required this.dispute,
    required this.badgeKind,
    required this.badgeLabel,
    required this.onTap,
  });

  final ProDispute dispute;
  final ZStatusKind badgeKind;
  final String badgeLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final d = dispute;
    final at = d.createdAt;
    final when = '${formatDay(s.lang, at)} ${at.year}, ${_hhmm(at)}';
    return ZCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(ZSpace.md, 18, ZSpace.md, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: ZSpace.sm,
                    runSpacing: ZSpace.xs,
                    children: [
                      Text(
                        d.orderNumber == null
                            ? d.serviceTitle
                            : '${s['orderNumberLabel']} №${d.orderNumber}',
                        style: t.titleMedium?.copyWith(
                          fontSize: 20,
                          height: 26 / 20,
                        ),
                      ),
                      ZStatusBadge(kind: badgeKind, label: badgeLabel),
                    ],
                  ),
                ),
                const SizedBox(height: ZSpace.sm),
                Text(
                  d.description,
                  style: t.bodyLarge,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: ZSpace.sm),
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                      color: z.muted,
                    ),
                    const SizedBox(width: ZSpace.xs),
                    Flexible(
                      child: Text(
                        when,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: ZSpace.xs),
          Icon(Icons.chevron_right, size: 24, color: z.muted),
        ],
      ),
    );
  }

  static String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}
