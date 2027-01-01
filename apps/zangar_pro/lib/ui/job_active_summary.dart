import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_info_card.dart';
import 'job_map_screen.dart';
import 'job_maps.dart';
import 'job_progress.dart';
import 'job_summary_head.dart';
import 'job_status_banner.dart';
import 'job_work_cards.dart';
import 'strings.dart';

/// The top of the job screen while the work is going on. V3.1 has no job-details frame for this state, so it keeps
/// its earlier layout. Server data only.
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

  void _openMap(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => JobMapScreen(job: job, onDirections: onDirections, onCall: onCall),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    const gap = SizedBox(height: ZSpace.sm);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ZCard(padding: const EdgeInsets.all(14), child: JobSummaryHead(job: job, total: _total, showNumber: false)),
        gap,
        // The running timer of the visit.
        JobStatusBanner(status: job.status, s: s, startedAt: job.startedAt),
        JobProgress.of(job, s),
        gap,
        JobInfoCard(dense: true, rows: [_address(context, s)]),
        gap,
        JobMapButtons(job: job),
        if (job.customerName != null) ...[gap, JobInfoCard(dense: true, rows: [_client(context, s)])],
        gap,
        JobWorkDetailsCard(job: job, estimate: _current, onEstimate: onEstimate),
      ],
    );
  }

  Widget _address(BuildContext context, Strings s) => JobInfoRow(
    key: const Key('job-map-open'),
    icon: Icons.location_on_outlined,
    title: s['clientAddressLabel'],
    value: job.address,
    valueKey: const Key('job-address'),
    onTap: () => _openMap(context),
    trailing: JobMapChip(icon: Icons.map_outlined, label: s['onMap'], onTap: () => _openMap(context)),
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

  /// The estimate the details row describes: a waiting one first, else the last decided one.
  Estimate? get _current {
    final live = estimates.where((e) => e.status != EstimateStatus.withdrawn);
    return live.where((e) => e.status == EstimateStatus.proposed).firstOrNull ?? live.lastOrNull;
  }

  int get _total => estimates
      .where((e) => e.status == EstimateStatus.approved)
      .fold<int>(0, (sum, e) => sum + e.amountTenge);
}
