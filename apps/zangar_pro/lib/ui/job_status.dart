import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';

ZStatusKind kindOf(JobStatus s) => switch (s) {
  JobStatus.assigned => ZStatusKind.pending,
  JobStatus.accepted ||
  JobStatus.enRoute ||
  JobStatus.arrived => ZStatusKind.confirmed,
  JobStatus.inProgress => ZStatusKind.pending,
  JobStatus.completed => ZStatusKind.success,
  JobStatus.cancelled => ZStatusKind.declined,
};

String statusLabel(Strings s, JobStatus st) => switch (st) {
  JobStatus.assigned => s['sNew'],
  JobStatus.accepted => s['sAccepted'],
  JobStatus.enRoute => s['sEnRoute'],
  JobStatus.arrived => s['sArrived'],
  JobStatus.inProgress => s['sInProgress'],
  JobStatus.completed => s['sCompleted'],
  JobStatus.cancelled => s['sCancelled'],
};
