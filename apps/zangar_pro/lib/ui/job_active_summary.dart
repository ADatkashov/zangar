import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_info_card.dart';
import 'job_map_screen.dart';
import 'job_maps.dart';
import 'job_progress.dart';
import 'job_route_actions.dart';
import 'job_route_strip.dart';
import 'job_summary_head.dart';
import 'job_status_banner.dart';
import 'job_work_cards.dart';
import 'strings.dart';

/// The top of the job screen while the visit is running: ref 29 (en route),
/// ref 31 (on site) and ref 33 (working). Server data only; the mock's district
/// line, chat buttons and live ETA have no source in the job contract.
class JobActiveSummary extends StatelessWidget {
  const JobActiveSummary({
    super.key,
    required this.job,
    required this.estimates,
    required this.busy,
    required this.onClient,
    required this.onCall,
    required this.onDirections,
    required this.onEstimate,
    this.sharing,
  });
  final Job job;
  final List<Estimate> estimates;
  final bool busy;
  final VoidCallback onClient;
  final Future<void> Function() onCall;
  final Future<void> Function() onDirections;
  final ValueChanged<Estimate> onEstimate;

  /// En route: the location consent control, under the route strip.
  final Widget? sharing;

  static bool covers(JobStatus status) =>
      status == JobStatus.enRoute || status == JobStatus.arrived || status == JobStatus.inProgress;

  void _openMap(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => JobMapScreen(job: job, onDirections: onDirections, onCall: onCall),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    const gap = SizedBox(height: ZSpace.sm);
    final head = ZCard(padding: const EdgeInsets.all(14), child: JobSummaryHead(job: job, total: _total, showNumber: false));
    final steps = JobProgress.of(job, s);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (job.status) {
        JobStatus.enRoute => [
          head,
          steps,
          gap,
          JobRouteStrip(job: job, onDirections: onDirections, onCall: onCall),
          ?sharing,
          gap,
          JobInfoCard(dense: true, rows: [_address(context, s), _time(s), ..._notes(s)]),
          gap,
          // The route action follows in the row below.
          JobMapButtons(job: job, showRoute: false),
          gap,
          JobRouteActions(job: job, busy: busy, onDirections: onDirections, onCall: onCall),
        ],
        JobStatus.arrived => [
          head,
          steps,
          gap,
          JobInfoCard(
            rows: [
              if (job.customerName != null) _client(context, s),
              _address(context, s),
              _time(s),
              ..._notes(s),
            ],
          ),
          gap,
          JobMapButtons(job: job),
        ],
        _ => [
          head,
          gap,
          // The running timer of the visit.
          JobStatusBanner(status: job.status, s: s, startedAt: job.startedAt),
          steps,
          gap,
          JobInfoCard(dense: true, rows: [_address(context, s)]),
          gap,
          JobMapButtons(job: job),
          if (job.customerName != null) ...[gap, JobInfoCard(dense: true, rows: [_client(context, s)])],
          gap,
          JobWorkDetailsCard(job: job, estimate: _current, onEstimate: onEstimate),
        ],
      },
    );
  }

  Widget _address(BuildContext context, Strings s) => JobInfoRow(
    key: const Key('job-map-open'),
    icon: Icons.location_on_outlined,
    title: s['clientAddressLabel'],
    value: job.address,
    valueKey: const Key('job-address'),
    onTap: () => _openMap(context),
    // En route the map panel above already opens the route (ref 29).
    trailing: job.status == JobStatus.enRoute
        ? null
        : JobMapChip(icon: Icons.map_outlined, label: s['onMap'], onTap: () => _openMap(context)),
  );

  Widget _time(Strings s) => JobInfoRow(
    icon: Icons.calendar_today_outlined,
    title: s['plannedTime'],
    value: formatSlotRange(s.lang, job.slot, job.slotEnd),
  );

  Widget _client(BuildContext context, Strings s) {
    final z = ZangarColors.of(context);
    return JobInfoRow(
      key: const Key('job-customer-card'),
      icon: Icons.person_outline,
      title: s['customer'],
      value: job.customerName,
      valueKey: const Key('job-customer'),
      onTap: onClient,
      trailing: Tooltip(
        message: s['callCustomer'],
        child: OutlinedButton.icon(
          key: const Key('job-call'),
          onPressed: busy ? null : onCall,
          icon: const Icon(Icons.call_outlined, size: 20),
          label: Text(s['callShort']),
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: z.primary),
        ),
      ),
    );
  }

  /// The note is the job description; materials are only a flag, so they never borrow its text.
  List<Widget> _notes(Strings s) {
    final note = job.note?.trim() ?? '';
    return [
      if (note.isNotEmpty) JobInfoRow(icon: Icons.description_outlined, title: s['clientComment'], value: note),
      if (job.materialsNeeded) JobInfoRow(icon: Icons.layers_outlined, title: s['materialsTitle'], value: s['materialsClarify']),
    ];
  }

  /// The estimate the details row describes: a waiting one first, else the last decided one.
  Estimate? get _current {
    final live = estimates.where((e) => e.status != EstimateStatus.withdrawn);
    return live.where((e) => e.status == EstimateStatus.proposed).firstOrNull ?? live.lastOrNull;
  }

  int get _total => estimates
      .where((e) => e.status == EstimateStatus.approved)
      .fold<int>(0, (sum, e) => sum + e.amountTenge);
}
