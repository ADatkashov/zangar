import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/job_filter.dart';
import 'strings.dart';

/// `V3/State/Empty` of the orders list. The action is real: reset the filter, refresh, or - on the empty Active
/// segment - jump to the New segment.
class JobsEmptyState extends StatelessWidget {
  const JobsEmptyState({super.key, required this.segment, required this.filterActive, required this.onReset, required this.onRefresh, required this.onGoToNew});
  final JobSegment segment;
  final bool filterActive;
  final VoidCallback onReset;
  final VoidCallback onRefresh;
  final VoidCallback onGoToNew;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final (title, body) = filterActive
        ? (s['jobsEmptyTitle'], s['jobsEmptyBody'])
        : switch (segment) {
            JobSegment.all => (s['jobsEmptyTitle'], s['jobsEmptyBody']),
            JobSegment.fresh => (s['noAssignedTitle'], s['noAssignedBody']),
            JobSegment.active => (s['activeEmptyTitle'], s['activeEmptyBody']),
            JobSegment.history => (s['historyEmptyTitle'], s['historyEmptyBody']),
          };
    final toNew = !filterActive && segment == JobSegment.active;
    return ZV31State.empty(
      key: const Key('jobs-empty'),
      title: title,
      body: body,
      action: toNew ? s['goToNewJobs'] : (filterActive ? s['reset'] : s['refresh']),
      onAction: toNew ? onGoToNew : (filterActive ? onReset : onRefresh),
    );
  }
}
