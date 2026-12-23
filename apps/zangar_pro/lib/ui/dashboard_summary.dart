import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// What the home tab derives from the loaded jobs: today's counters, the new orders awaiting
/// acceptance and the next open job. Pure, so it is testable without a widget tree.
class DashboardDay {
  DashboardDay._({
    required this.assignedToday,
    required this.inWorkToday,
    required this.doneToday,
    required this.fresh,
    required this.next,
  });

  factory DashboardDay.from(List<Job> jobs, DateTime now) {
    bool sameDay(DateTime a) =>
        a.year == now.year && a.month == now.month && a.day == now.day;
    final today = jobs.where((j) => sameDay(j.slot)).toList();
    final assignedToday = today
        .where((j) => j.status == JobStatus.assigned)
        .length;
    final inWorkToday = today
        .where(
          (j) =>
              j.status == JobStatus.accepted ||
              j.status == JobStatus.enRoute ||
              j.status == JobStatus.arrived ||
              j.status == JobStatus.inProgress,
        )
        .length;
    final doneToday = today
        .where((j) => j.status == JobStatus.completed)
        .length;
    final fresh = jobs.where((j) => j.status == JobStatus.assigned).toList()
      ..sort((a, b) => a.slot.compareTo(b.slot));
    final next =
        jobs
            .where(
              (j) =>
                  j.status != JobStatus.completed &&
                  j.status != JobStatus.cancelled,
            )
            .toList()
          ..sort((a, b) => a.slot.compareTo(b.slot));
    return DashboardDay._(
      assignedToday: assignedToday,
      inWorkToday: inWorkToday,
      doneToday: doneToday,
      fresh: fresh,
      next: next,
    );
  }

  final int assignedToday;
  final int inWorkToday;
  final int doneToday;

  /// Assigned (not yet accepted) jobs, soonest first.
  final List<Job> fresh;

  /// Jobs that are neither completed nor cancelled, soonest first.
  final List<Job> next;
}

/// «Мои заказы сегодня» + «Смотреть все». Below 360dp the link drops under the title so
/// 320dp/200% text cannot squeeze the title narrower than its first word.
class DashboardSummaryHeader extends StatelessWidget {
  const DashboardSummaryHeader({
    super.key,
    required this.style,
    required this.onViewAll,
  });

  final TextStyle? style;

  /// Null hides the link (test hosts).
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final title = Semantics(
      header: true,
      child: Text(
        s['myJobsToday'],
        style: style?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
    if (onViewAll == null) return title;
    final link = TextButton(
      key: const Key('summary-view-all'),
      onPressed: onViewAll,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              s['viewAll'],
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          const Icon(Icons.chevron_right, size: 22),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 360) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [title, link],
          );
        }
        return Row(
          children: [
            Expanded(child: title),
            link,
          ],
        );
      },
    );
  }
}

class DashboardSummaryTile extends StatelessWidget {
  const DashboardSummaryTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.plainIcon = false,
  });
  final IconData icon;
  final int value;
  final String label;

  /// Calendar tile: bare outlined icon; the other two sit in a soft round badge (reference).
  final bool plainIcon;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
      decoration: BoxDecoration(
        color: ProPalette.tile(dark),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (plainIcon)
                Icon(icon, color: z.primary, size: 24)
              else
                Container(
                  width: 31,
                  height: 31,
                  decoration: BoxDecoration(
                    color: dark
                        ? const Color(0xFF1F5B3F)
                        : const Color(0xFFC6EFD2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: z.primary, size: 20),
                ),
              const SizedBox(width: 12),
              Text(
                '$value',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: z.ink,
                  height: 1.1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14.5, height: 1.2, color: z.ink),
          ),
        ],
      ),
    );
  }
}
