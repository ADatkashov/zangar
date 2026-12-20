import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_card.dart' show relativeDay;
import 'job_status.dart' show kindOf, statusLabel;
import 'pro_chrome.dart';
import 'strings.dart';

/// Ref 14 banner: emerald gradient card with a bell, white text and the order below it.
class DashboardNewJobBanner extends StatelessWidget {
  const DashboardNewJobBanner({
    super.key,
    required this.title,
    required this.body,
    required this.onOpen,
  });
  final String title;
  final String body;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      color: Colors.transparent,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF16C69F), Color(0xFF05A172), Color(0xFF027150)],
            stops: [0, 0.4, 1],
          ),
        ),
        child: InkWell(
          key: const Key('new-job-open'),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: [
                const Icon(
                  Icons.notifications_none_rounded,
                  color: Colors.white,
                  size: 54,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        body,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.3,
                          color: Colors.white.withValues(alpha: 0.92),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ref 13: the unavailable state - title, calendar-with-minus illustration, amber notice, «Стать доступным».
class DashboardUnavailableBlock extends StatelessWidget {
  const DashboardUnavailableBlock({
    super.key,
    required this.s,
    required this.onBecomeAvailable,
  });
  final Strings s;
  final VoidCallback onBecomeAvailable;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      key: const Key('unavailable-block'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s['unavailTitle'],
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: z.ink,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          s['availableOff'],
          style: TextStyle(fontSize: 17, color: z.muted, height: 1.3),
        ),
        const SizedBox(height: 16),
        Center(child: ProCalendarIllustration(available: false, size: 190)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF3A2F1B) : const Color(0xFFFFEFD2),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.remove_circle_outline,
                size: 44,
                color: Color(0xFFE59B1F),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['unavailCardTitle'],
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: z.ink,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s['unavailCardBody'],
                      style: TextStyle(
                        fontSize: 16,
                        color: z.muted,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 54,
          child: FilledButton.icon(
            key: const Key('become-available'),
            onPressed: onBecomeAvailable,
            icon: const Icon(Icons.play_arrow_outlined, size: 26),
            label: Text(s['becomeAvailable']),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF047857),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

/// «Ближайший заказ» card of ref 10: tool tile, title + soft status pill, address/time rows and a
/// full-width emerald button.
class DashboardNextJobCard extends StatelessWidget {
  const DashboardNextJobCard({
    super.key,
    required this.job,
    required this.s,
    required this.onOpen,
  });
  final Job job;
  final Strings s;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    if (job.status == JobStatus.assigned) {
      return _AssignedCard(job: job, s: s, onOpen: onOpen);
    }
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final badge = job.status == JobStatus.assigned
        ? (z.primary, ProPalette.tile(dark))
        : switch (kindOf(job.status)) {
            ZStatusKind.success ||
            ZStatusKind.confirmed => (z.primary, ProPalette.tile(dark)),
            ZStatusKind.pending ||
            ZStatusKind.declined => (z.pending.fg, z.pending.bg),
            ZStatusKind.danger => (z.danger, z.card),
            ZStatusKind.neutral => (z.neutral.fg, z.neutral.bg),
          };
    final row = t.bodyLarge?.copyWith(fontSize: 15, height: 1.2, color: z.ink);
    Widget fact(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        children: [
          Icon(icon, size: 20, color: z.muted),
          const SizedBox(width: 9),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: row,
            ),
          ),
        ],
      ),
    );
    return Container(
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
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            job.serviceTitle,
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 18.5,
                              fontWeight: FontWeight.w800,
                              color: z.ink,
                              height: 1.2,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: badge.$2,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              job.status == JobStatus.assigned
                                  ? s['sAssignedShort']
                                  : statusLabel(s, job.status),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: badge.$1,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                      fact(Icons.location_on_outlined, job.address),
                      fact(
                        Icons.schedule_outlined,
                        formatSlotRange(s.lang, job.slot, job.slotEnd),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 17),
          SizedBox(
            height: 46,
            child: FilledButton.icon(
              key: const Key('next-job-open'),
              onPressed: onOpen,
              icon: const Icon(Icons.near_me, size: 22),
              label: Text(
                s['openJob'],
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF028156),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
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
          const SizedBox(height: 14),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              key: const Key('next-job-open'),
              onPressed: onOpen,
              icon: const Icon(Icons.check, size: 24),
              label: Text(s['accept']),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF028156),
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
            height: 46,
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
