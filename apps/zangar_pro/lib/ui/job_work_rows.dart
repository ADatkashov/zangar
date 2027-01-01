import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'plural.dart';
import 'pro_kit.dart';
import 'stages_screen.dart';
import 'strings.dart';
import 'today_widgets.dart';

/// What the price row says about the order's estimates: the one awaiting an answer first, then the agreed sum,
/// then a refusal; with none, what the row is for.
String priceRowSubtitle(Strings s, List<Estimate> estimates) {
  final waiting = estimates.where((e) => e.status == EstimateStatus.proposed).firstOrNull;
  if (waiting != null) return s['priceAwaiting'].replaceFirst('{a}', ProKit.money(waiting.amountTenge));
  final approved = estimates.where((e) => e.status == EstimateStatus.approved);
  if (approved.isNotEmpty) {
    return s['priceApproved'].replaceFirst('{a}', ProKit.money(approved.fold(0, (sum, e) => sum + e.amountTenge)));
  }
  if (estimates.any((e) => e.status == EstimateStatus.rejected)) return s['priceRejected'];
  return s['todayPriceHint'];
}

/// «{d} из {n} этапов готово», from the server's list.
String stagesRowSubtitle(Strings s, WorkReport report) => report.stages.isEmpty
    ? s['stagesNone']
    : s.plural('stagesDone', report.stages.length).replaceFirst('{d}', '${report.done}');

/// The «Этапы и комментарий» row. [reportOnly] is the completed job's report: a count, and no row when nothing was
/// written. Absent where the server stand-in has no work report.
class StagesRow extends StatefulWidget {
  const StagesRow({super.key, required this.api, required this.job, this.reportOnly = false, this.reread});
  final JobsApi api;
  final Job job;
  final bool reportOnly;

  /// A new value (the host has read its screen again) reads the report again.
  final Object? reread;

  @override
  State<StagesRow> createState() => _StagesRowState();
}

class _StagesRowState extends State<StagesRow> {
  WorkReport? _report;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(StagesRow old) {
    super.didUpdateWidget(old);
    if (old.reread != widget.reread || old.job.id != widget.job.id) _load();
  }

  Future<void> _load() async {
    final api = jobStagesOf(widget.api);
    if (api == null) return;
    try {
      final report = await api.workReport(widget.job.id);
      if (mounted) {
        setState(() {
          _report = report;
          _failed = false;
        });
      }
    } on Object {
      // What was read stays on screen.
      if (mounted) setState(() => _failed = _report == null);
    }
  }

  Future<void> _open(JobStagesApi api) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => StagesScreen(api: api, job: widget.job)),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final api = jobStagesOf(widget.api);
    if (api == null) return const SizedBox.shrink();
    final s = Strings.of(context);
    final report = _report;
    final empty = report == null || (report.stages.isEmpty && report.comment == null);
    final subtitle = _failed
        ? s['stagesLoadFailed']
        : report == null
        ? ''
        : !widget.reportOnly
        ? stagesRowSubtitle(s, report)
        : report.stages.isEmpty
        ? s['masterCommentPresent']
        : s.plural('stagesCount', report.stages.length);
    return RealtimeRefresh(
      topics: const {RealtimeTopics.order},
      bookingId: widget.job.id,
      onRefresh: _load,
      child: widget.reportOnly && !_failed && empty
          ? const SizedBox.shrink()
          : Padding(
              // In the report the blocks stand 12 apart; under a job card the rows follow each other.
              padding: EdgeInsets.only(top: widget.reportOnly ? 12 : 0),
              child: TodayRow(
                key: const Key('job-stages'),
                icon: Icons.assignment_outlined,
                title: s['stagesTitle'],
                subtitle: subtitle,
                onTap: () => _open(api),
              ),
            ),
    );
  }
}
