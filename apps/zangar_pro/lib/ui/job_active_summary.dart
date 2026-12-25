import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_info_card.dart';
import 'job_map_screen.dart';
import 'job_maps.dart';
import 'job_progress.dart';
import 'job_route_actions.dart';
import 'job_route_strip.dart';
import 'job_status.dart' show statusLabel;
import 'job_status_banner.dart';
import 'pro_chrome.dart';
import 'pro_kit.dart';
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
  });
  final Job job;
  final List<Estimate> estimates;
  final bool busy;
  final VoidCallback onClient;
  final Future<void> Function() onCall;
  final Future<void> Function() onDirections;
  final ValueChanged<Estimate> onEstimate;

  static bool covers(JobStatus status) =>
      status == JobStatus.enRoute || status == JobStatus.arrived || status == JobStatus.inProgress;

  void _openMap(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => JobMapScreen(job: job, onDirections: onDirections, onCall: onCall),
    ),
  );

  Map<JobStatus, DateTime> get _stepTimes => {
    JobStatus.accepted: ?job.acceptedAt,
    JobStatus.enRoute: ?job.enRouteAt,
    JobStatus.arrived: ?job.arrivedAt,
    JobStatus.inProgress: ?job.startedAt,
  };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    const gap = SizedBox(height: ZSpace.sm);
    final banner = JobStatusBanner(status: job.status, s: s, startedAt: job.startedAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (job.status) {
        JobStatus.enRoute => [
          banner,
          gap,
          JobProgress(status: job.status, strings: s, stepTimes: _stepTimes),
          gap,
          JobRouteStrip(job: job, onDirections: onDirections, onCall: onCall),
          gap,
          JobInfoCard(dense: true, rows: [_address(context, s), _time(s), ..._notes(s)]),
          gap,
          // The route action follows in the row below.
          JobMapButtons(job: job, showRoute: false),
          gap,
          JobRouteActions(job: job, busy: busy, onDirections: onDirections, onCall: onCall),
        ],
        JobStatus.arrived => [
          banner,
          gap,
          JobInfoCard(
            rows: [
              _service(s),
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
          _workCard(context, s, banner),
          gap,
          JobInfoCard(dense: true, rows: [_address(context, s)]),
          gap,
          JobMapButtons(job: job),
          if (job.customerName != null) ...[gap, JobInfoCard(dense: true, rows: [_client(context, s)])],
          gap,
          JobInfoCard(
            dense: true,
            rows: [
              ..._notes(s),
              _time(s),
              if (_current != null) _estimateRow(context, s, _current!),
            ],
          ),
        ],
      },
    );
  }

  Widget _pill(Strings s) =>
      ProStatusPill(key: const Key('job-status'), status: job.status, label: statusLabel(s, job.status));

  Widget _service(Strings s) => JobInfoRow(
    icon: Icons.build_outlined,
    title: job.serviceTitle,
    trailing: _pill(s),
  );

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
    final dark = Theme.of(context).brightness == Brightness.dark;
    return JobInfoRow(
      key: const Key('job-customer-card'),
      icon: Icons.person_outline,
      title: s['customer'],
      value: job.customerName,
      valueKey: const Key('job-customer'),
      onTap: onClient,
      trailing: IconButton(
        key: const Key('job-call'),
        tooltip: s['callCustomer'],
        onPressed: busy ? null : onCall,
        icon: Icon(Icons.call_outlined, color: z.primary, size: 24),
        style: IconButton.styleFrom(minimumSize: const Size(48, 48), backgroundColor: ProPalette.tile(dark)),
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

  Widget _estimateRow(BuildContext context, Strings s, Estimate e) => JobInfoRow(
    key: const Key('job-estimate-row'),
    icon: Icons.receipt_long_outlined,
    title: s['estimateTitle'],
    value: '${s['pS${e.status.name}']} · ${ProKit.money(e.amountTenge)}',
    onTap: () => onEstimate(e),
    trailing: Icon(Icons.chevron_right, color: ZangarColors.of(context).muted, size: 24),
  );

  /// Ref 33: order header with the approved total, progress and the live timer in one card.
  Widget _workCard(BuildContext context, Strings s, Widget banner) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final total = estimates
        .where((e) => e.status == EstimateStatus.approved)
        .fold<int>(0, (sum, e) => sum + e.amountTenge);
    return ZCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.build_outlined, color: z.primary, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: ZSpace.sm,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (job.orderNumber != null)
                          Text(
                            s['orderNumberTitle'].replaceAll('{n}', job.orderNumber!),
                            style: TextStyle(fontFamily: 'Manrope', fontSize: 17, fontWeight: FontWeight.w800, color: z.ink),
                          ),
                        _pill(s),
                        if (total > 0)
                          Text(
                            ProKit.money(total),
                            key: const Key('job-approved-total'),
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: z.ink),
                          ),
                      ],
                    ),
                    Text(job.serviceTitle, style: TextStyle(fontSize: 14, color: z.ink)),
                  ],
                ),
              ),
            ],
          ),
          JobProgress(status: job.status, strings: s, stepTimes: _stepTimes, flat: true),
          banner,
        ],
      ),
    );
  }
}
