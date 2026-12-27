import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'estimate_detail_screen.dart';
import 'live_value.dart';

/// The estimate screen that follows the client's answer while it is open. [canRevise] is the job's price stage.
Widget liveEstimateDetail({
  required JobsApi api,
  required Job job,
  required Estimate estimate,
  required bool canRevise,
  required Future<void> Function(Estimate) onWithdraw,
  required VoidCallback onRevise,
}) => LiveValue<List<Estimate>>(
  initial: [estimate],
  topics: const {RealtimeTopics.order},
  bookingId: job.id,
  load: () => api.estimates(job.id),
  builder: (context, list) {
    final current = list.where((e) => e.id == estimate.id).firstOrNull ?? estimate;
    final open = list.any((e) => e.status == EstimateStatus.proposed);
    return EstimateDetailScreen(
      estimate: current,
      job: job,
      onWithdraw: () => onWithdraw(current),
      onRevise: canRevise && !open ? onRevise : null,
    );
  },
);
