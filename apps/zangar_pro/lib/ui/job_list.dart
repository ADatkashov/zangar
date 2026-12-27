import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_card.dart';
import 'job_status.dart';
import 'strings.dart';

import '../jobs/job_filter.dart';

class JobList extends StatelessWidget {
  const JobList({
    super.key,
    required this.header,
    required this.jobs,
    required this.segment,
    required this.onRefresh,
    required this.onOpen,
  });
  final List<Widget> header;
  final List<Job> jobs;
  final JobSegment segment;
  final Future<void> Function() onRefresh;
  final ValueChanged<Job> onOpen;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: Builder(
        builder: (context) {
          // history is grouped by day (ref 19); the other segments are a flat list
          final rows = <Object>[];
          DateTime? lastDay;
          for (final j in jobs) {
            final d = DateTime(j.slot.year, j.slot.month, j.slot.day);
            if (segment == JobSegment.history && d != lastDay) {
              rows.add(relativeDay(s, j.slot));
              lastDay = d;
            }
            rows.add(j);
          }
          return ListView.separated(
            key: PageStorageKey<String>('jobs-list-${segment.name}'),
            padding: const EdgeInsets.only(bottom: 16),
            itemCount: rows.length + 1,
            separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 8 : 12),
            itemBuilder: (context, i) {
              if (i == 0) {
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: header);
              }
              final row = rows[i - 1];
              if (row is String) {
                final z = ZangarColors.of(context);
                return Padding(
                  padding: const EdgeInsets.fromLTRB(22, 4, 18, 0),
                  child: Text(
                    row,
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 15, fontWeight: FontWeight.w800, color: z.muted),
                  ),
                );
              }
              final j = row as Job;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: KeyedSubtree(
                  key: Key('job-${j.id}'),
                  child: ProJobCard(
                    job: j,
                    statusLabel: statusLabel(s, j.status),
                    onTap: () => onOpen(j),
                    variant: switch (segment) {
                      JobSegment.fresh => ProJobCardVariant.fresh,
                      JobSegment.active => ProJobCardVariant.active,
                      JobSegment.history => ProJobCardVariant.history,
                      JobSegment.all => ProJobCardVariant.standard,
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Segment chip with a count capsule (refs 16-19): selected = deep emerald, white text.
class JobSegmentChip extends StatelessWidget {
  const JobSegmentChip({
    super.key,
    required this.label,
    required this.labelKey,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final Key labelKey;
  final int count;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = selected ? Colors.white : z.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? const Color(0xFF07784F) : z.card,
        shape: StadiumBorder(side: BorderSide(color: selected ? Colors.transparent : z.outline.withValues(alpha: 0.6))),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    key: labelKey,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: fg),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.28)
                          : (dark ? const Color(0xFF2A2D36) : const Color(0xFFEFEDEA)),
                      shape: count < 100 ? BoxShape.circle : BoxShape.rectangle,
                      borderRadius: count < 100 ? null : BorderRadius.circular(13),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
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
