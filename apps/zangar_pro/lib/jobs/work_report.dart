import 'jobs_contract.dart';
import 'jobs_transport.dart';

/// `Stage.status`; it only moves forward.
enum StageStatus {
  pending('pending'),
  inProgress('in_progress'),
  done('done');

  const StageStatus(this.wire);
  final String wire;

  static StageStatus of(String wire) => values.firstWhere((s) => s.wire == wire);
}

class WorkStage {
  const WorkStage({required this.id, required this.position, required this.title, required this.status});

  factory WorkStage.fromJson(Map<String, dynamic> j) => WorkStage(
    id: j['id'] as String,
    position: (j['position'] as num).toInt(),
    title: j['title'] as String,
    status: StageStatus.of(j['status'] as String),
  );

  final String id;
  final int position;
  final String title;
  final StageStatus status;
}

/// `GET /pro/jobs/{id}/work-report`: the stages and the one comment the customer and the company see.
class WorkReport {
  const WorkReport({this.stages = const [], this.comment});

  factory WorkReport.fromJson(Map<String, dynamic> j) => WorkReport(
    stages: [for (final s in j['stages'] as List<dynamic>) WorkStage.fromJson(s as Map<String, dynamic>)],
    comment: (j['masterComment'] as Map<String, dynamic>?)?['comment'] as String?,
  );

  final List<WorkStage> stages;
  final String? comment;

  int get done => stages.where((s) => s.status == StageStatus.done).length;
}

/// Limits of the contract (`StageCreate.title`, `MasterCommentUpdate.comment`, stages per order).
const stageTitleMax = 80;
const masterCommentMax = 500;
const stagesMax = 12;

/// The work report of a job; a separate capability so that a server stand-in without it shows no row.
abstract class JobStagesApi {
  Future<WorkReport> workReport(String jobId);

  /// [key] is the `Idempotency-Key`: a repeat of the same request adds nothing.
  Future<WorkStage> addStage(String jobId, String title, {required String key});
  Future<WorkStage> advanceStage(String jobId, String stageId, StageStatus to);
  Future<String> saveMasterComment(String jobId, String comment);
}

JobStagesApi? jobStagesOf(JobsApi api) => api is JobStagesApi ? api as JobStagesApi : null;

/// `/pro/jobs/{id}/work-report`, `/stages` and `/master-comment`.
class WorkReportApi {
  const WorkReportApi(this.transport);

  final JobsTransport transport;

  Future<WorkReport> read(String jobId) async =>
      WorkReport.fromJson(await transport.request('GET', 'jobs/$jobId/work-report') as Map<String, dynamic>);

  Future<WorkStage> add(String jobId, String title, String key) async => WorkStage.fromJson(
    await transport.request(
      'POST',
      'jobs/$jobId/stages',
      body: {'title': title},
      headers: {'Idempotency-Key': key},
      okStatus: 201,
    ) as Map<String, dynamic>,
  );

  Future<WorkStage> advance(String jobId, String stageId, StageStatus to) async => WorkStage.fromJson(
    await transport.request('PATCH', 'jobs/$jobId/stages/$stageId', body: {'status': to.wire}) as Map<String, dynamic>,
  );

  Future<String> saveComment(String jobId, String comment) async {
    final body = await transport.request('PUT', 'jobs/$jobId/master-comment', body: {'comment': comment});
    return (body as Map<String, dynamic>)['comment'] as String;
  }
}
