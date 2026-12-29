import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_card.dart' show ProJobCard, relativeDay;
import 'job_maps.dart';
import 'job_status.dart' show statusLabel;
import 'pro_chrome.dart';
import 'strings.dart';
import 'pro_palette.dart';

/// A current job of the home tab: the V2 order card, or the highlighted card while a new assignment is unread.
class DashboardNextJobCard extends StatelessWidget {
  const DashboardNextJobCard({
    super.key,
    required this.job,
    required this.s,
    required this.onOpen,
    this.detailed = false,
  });
  final Job job;
  final Strings s;
  final VoidCallback onOpen;

  /// Ref 14 card (accept / details) while a new-assignment notification is unread; otherwise the quiet ref 10 card.
  final bool detailed;

  @override
  Widget build(BuildContext context) {
    if (detailed && job.status == JobStatus.assigned) {
      return _AssignedCard(job: job, s: s, onOpen: onOpen);
    }
    return ProJobCard(
      job: job,
      statusLabel: job.status == JobStatus.assigned ? s['sAssignedShort'] : statusLabel(s, job.status),
      onTap: onOpen,
    );
  }
}

/// Ref 14: the highlighted assigned order - «Назначен вам» pill + number, tool tile + title, address/date/time rows,
/// [Принять заказ] (opens the order: the confirmation dialog lives there) and [Открыть детали].
class _AssignedCard extends StatelessWidget {
  const _AssignedCard({
    required this.job,
    required this.s,
    required this.onOpen,
  });
  final Job job;
  final Strings s;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget fact(IconData icon, String text, {bool chevron = false}) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Icon(icon, size: 21, color: z.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 15.5, height: 1.25, color: z.ink),
            ),
          ),
          if (chevron)
            Icon(
              Icons.chevron_right,
              size: 24,
              color: z.ink.withValues(alpha: 0.6),
            ),
        ],
      ),
    );
    return Container(
      key: const Key('assigned-card'),
      decoration: BoxDecoration(
        color: z.card,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.3 : 0.07),
            blurRadius: 16,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: ProPalette.tile(dark),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.person_outline, size: 18, color: z.primary),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          s['assignedToYou'],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: z.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (job.orderNumber != null) ...[
                const SizedBox(width: 8),
                Text(
                  '№ ${job.orderNumber}',
                  style: TextStyle(fontSize: 14.5, color: z.muted),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: ProPalette.tile(dark),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.handyman_outlined,
                  color: z.primary,
                  size: 30,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  job.serviceTitle,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: z.ink,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: z.outline),
          fact(Icons.location_on_outlined, job.address, chevron: true),
          fact(Icons.calendar_today_outlined, relativeDay(s, job.slot)),
          fact(Icons.schedule_outlined, formatTimeRange(job.slot, job.slotEnd)),
          const SizedBox(height: 12),
          JobMapButtons(job: job),
          const SizedBox(height: 14),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              key: const Key('next-job-open'),
              onPressed: onOpen,
              icon: const Icon(Icons.check, size: 24),
              label: Text(s['accept']),
              style: FilledButton.styleFrom(
                backgroundColor: ProPalette.action,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: FilledButton(
              key: const Key('assigned-details'),
              onPressed: onOpen,
              style: FilledButton.styleFrom(
                backgroundColor: ProPalette.tile(dark),
                foregroundColor: z.ink,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(fontSize: 16.5, fontWeight: FontWeight.w700),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      s['openDetails'],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, size: 22),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
