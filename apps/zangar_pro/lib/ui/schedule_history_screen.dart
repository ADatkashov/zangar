import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/job_filter.dart';
import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_screen.dart';
import 'job_status.dart' show statusLabel;
import 'load_error_state.dart';
import 'schedule_day_row.dart' show scheduleGlyph;
import 'schedule_filter_sheet.dart';
import 'schedule_widgets.dart' show ScheduleTheme;
import 'strings.dart';

bool _done(Job j) => j.status == JobStatus.completed;
bool _closed(Job j) => _done(j) || j.status == JobStatus.cancelled;

/// The orders of the history search: [query] over number, service and address; [status] all, active
/// or done; [order.period] as in the orders filter. «By time» is newest first; «by status» puts the
/// open ones first, then completed, then cancelled.
List<Job> scheduleHistory(List<Job> jobs, String query, String status, ScheduleOrder order) {
  final q = query.trim().toLowerCase();
  final period = JobFilter(period: order.period);
  int rank(Job j) => !_closed(j) ? 0 : (_done(j) ? 1 : 2);
  return jobs.where((j) {
    if (q.isNotEmpty && !'${j.orderNumber ?? ''} ${j.serviceTitle} ${j.address}'.toLowerCase().contains(q)) return false;
    if (status == 'active' && _closed(j)) return false;
    if (status == 'done' && !_done(j)) return false;
    return period.matches(j);
  }).toList()..sort((a, b) {
    final byStatus = order.byStatus ? rank(a) - rank(b) : 0;
    return byStatus != 0 ? byStatus : b.slot.compareTo(a.slot);
  });
}

/// V3.1 «history and search» over the specialist's own orders.
class ScheduleHistoryScreen extends StatefulWidget {
  const ScheduleHistoryScreen({super.key, required this.api});
  final JobsApi api;

  @override
  State<ScheduleHistoryScreen> createState() => _ScheduleHistoryScreenState();
}

class _ScheduleHistoryScreenState extends State<ScheduleHistoryScreen> {
  List<Job>? _jobs;
  Object? _error;
  String _query = '';
  String _status = 'all';
  ScheduleOrder _order = const ScheduleOrder();

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// A failed reload keeps the list on screen.
  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final jobs = await widget.api.list();
      if (mounted) setState(() => _jobs = jobs);
    } catch (e) {
      if (mounted && _jobs == null) setState(() => _error = e);
    }
  }

  Future<void> _open(Job job) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => JobScreen(job: job, api: widget.api)));
    if (mounted) _load();
  }

  Future<void> _filter() async {
    final order = await showScheduleFilter(context, _order);
    if (order != null && mounted) setState(() => _order = order);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RealtimeRefresh(
      topics: const {RealtimeTopics.order},
      onRefresh: _load,
      child: ScheduleTheme(child: Builder(builder: (context) => _page(context, s))),
    );
  }

  Widget _page(BuildContext context, Strings s) => Scaffold(
        body: Column(
          children: [
            ZV31AppBar.back(
              title: s['scheduleHistory'],
              backLabel: MaterialLocalizations.of(context).backButtonTooltip,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(child: _body(s)),
          ],
        ),
      );

  Widget _body(Strings s) {
    final error = _error;
    if (error != null) return ProLoadErrorState(key: const Key('history-error'), error: error, onRetry: _load);
    final jobs = _jobs;
    if (jobs == null) {
      return const Padding(padding: EdgeInsets.all(20), child: ZSkeleton(height: 160));
    }
    final found = scheduleHistory(jobs, _query, _status, _order);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        children: [
          ZV31Search(
            key: const Key('history-search'),
            hint: s['scheduleSearchHint'],
            clearLabel: s['clear'],
            filterLabel: s['scheduleFilter'],
            onFilter: _filter,
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final (value, label) in const [
                ('all', 'scheduleChipAll'),
                ('active', 'scheduleChipActive'),
                ('done', 'scheduleChipDone'),
              ])
                ScheduleChoice(
                  key: Key('history-status-$value'),
                  label: s[label],
                  selected: _status == value,
                  onTap: () => setState(() => _status = value),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (found.isEmpty)
            Padding(
              key: const Key('history-empty'),
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(s['scheduleNothingFound'], textAlign: TextAlign.center),
            )
          else
            for (final j in found) _row(s, j),
        ],
      ),
    );
  }

  Widget _row(Strings s, Job j) {
    final date = formatDayLong(s.lang, j.slot).split(' ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ZV31ListRow(
      key: Key('history-job-${j.id}'),
      icon: scheduleGlyph(j.status),
      title: j.serviceTitle,
      subtitle: [
        '${date.first} ${date.last.substring(0, 3)}',
        if (j.orderNumber != null) '№${j.orderNumber}',
        statusLabel(s, j.status),
      ].join(' · '),
      onTap: () => _open(j),
      ),
    );
  }
}
