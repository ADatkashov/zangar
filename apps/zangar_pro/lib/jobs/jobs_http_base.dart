import 'jobs_contract.dart';
import 'jobs_transport.dart';
import 'models.dart';
import 'own_hours.dart';
import 'work_report.dart';

/// The parts of the HTTP client that only forward to the transport: the working hours and the work report.
abstract class HttpJobsBase implements JobsApi, JobStagesApi, OwnHoursApi {
  JobsTransport get transport;

  late final _report = WorkReportApi(transport);

  @override
  Future<WorkReport> workReport(String jobId) => _report.read(jobId);

  @override
  Future<WorkStage> addStage(String jobId, String title, {required String key}) => _report.add(jobId, title, key);

  @override
  Future<WorkStage> advanceStage(String jobId, String stageId, StageStatus to) => _report.advance(jobId, stageId, to);

  @override
  Future<String> saveMasterComment(String jobId, String comment) => _report.saveComment(jobId, comment);

  @override
  Future<List<ProScheduleDay>> companySchedule() => _scheduleDays('days');

  @override
  Future<List<ProScheduleDay>> ownSchedule() => _scheduleDays('ownDays');

  Future<List<ProScheduleDay>> _scheduleDays(String field) async {
    final body = await transport.request('GET', 'schedule');
    final days = (body as Map<String, dynamic>)[field] as List<dynamic>? ?? const [];
    return [
      for (final d in days)
        ProScheduleDay(
          weekday: ((d as Map<String, dynamic>)['weekday'] as num).toInt(),
          start: d['start'] as String,
          end: d['end'] as String,
        ),
    ];
  }
}
