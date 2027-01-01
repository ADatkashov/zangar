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
      child: ListView.separated(
        key: PageStorageKey<String>('jobs-list-${segment.name}'),
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: jobs.length + 1,
        separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 4 : 8),
        itemBuilder: (context, i) {
          if (i == 0) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: header);
          final j = jobs[i - 1];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: KeyedSubtree(
              key: Key('job-${j.id}'),
              child: ProJobCard(job: j, statusLabel: statusLabel(s, j.status), onTap: () => onOpen(j)),
            ),
          );
        },
      ),
    );
  }
}

/// `V3/Chip`: a 40 px outlined choice in a 48 px touch target; the selected one is tinted.
class ProChip extends StatelessWidget {
  const ProChip({super.key, required this.child, required this.selected, required this.onTap, this.padding = 8});
  final Widget child;
  final bool selected;
  final VoidCallback? onTap;

  /// Horizontal padding: the filter choices are wider than the segment chips.
  final double padding;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusChip);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Ink(
            decoration: BoxDecoration(
              color: selected ? z.primarySoft : Colors.transparent,
              borderRadius: radius,
              border: Border.all(color: selected ? z.primary : z.controlBorder),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: DefaultTextStyle.merge(
                    style: ZV31Text.label.copyWith(color: selected ? z.onPrimarySoft : z.ink),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Segment chip with its count: «Все 5».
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
    final z = ZV31.of(context);
    return ProChip(
      selected: selected,
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Flexible(child: Text(label, key: labelKey)),
          Text('$count', style: TextStyle(color: selected ? z.onPrimarySoft : z.inkMuted)),
        ],
      ),
    );
  }
}
