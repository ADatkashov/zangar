import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_map_screen.dart';
import 'job_maps.dart';
import 'job_summary_head.dart';
import 'pro_chrome.dart';
import 'strings.dart';
import 'job_cards.dart';
import 'job_cancellation_card.dart';

class JobDetailsCard extends StatelessWidget {
  const JobDetailsCard({
    super.key,
    required this.job,
    required this.busy,
    required this.onClient,
    required this.onCall,
    required this.onDirections,
  });
  final Job job;
  final bool busy;
  final VoidCallback onClient;
  final Future<void> Function() onCall;
  final Future<void> Function() onDirections;

  /// The customer may be called while the job is live (not completed/cancelled).
  bool get _callable => job.status.index <= JobStatus.inProgress.index;

  Widget _customerCard(BuildContext context, Strings s, ZangarColors z, bool dark) {
    return JobSubCard(
            key: const Key('job-customer-card'),
            onTap: onClient,
            child: Row(
              children: [
                Icon(Icons.person_outline, color: z.primary, size: 28),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['customer'],
                        style: TextStyle(
                          fontSize: 14,
                          color: z.muted,
                          height: 1.2,
                        ),
                      ),
                      Text(
                        job.customerName!,
                        key: const Key('job-customer'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_callable) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    key: const Key('job-call'),
                    tooltip: s['callCustomer'],
                    onPressed: busy ? null : onCall,
                    icon: Icon(Icons.call_outlined, color: z.primary, size: 26),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      backgroundColor: ProPalette.tile(dark),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: JobSummaryHead(job: job)),
        const SizedBox(height: 12),
        JobSubCard(
          child: InkWell(
            key: const Key('job-map-open'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => JobMapScreen(
                  job: job,
                  onDirections: onDirections,
                  onCall: onCall,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Icon(Icons.location_on_outlined, color: z.primary, size: 28),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      job.address,
                      key: const Key('job-address'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: z.ink,
                        height: 1.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _AddressTrailing(job: job, onDirections: onDirections),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        // An accepted order keeps its one-tap route in the address row above.
        JobMapButtons(job: job, showRoute: false),
        if (job.status == JobStatus.cancelled && job.cancelReasonCategory != null)
          JobCancelReason(category: job.cancelReasonCategory!),
        if (job.customerName != null) ...[
          const SizedBox(height: 8),
                    _customerCard(context, s, z, dark),
        ],
        if (job.status != JobStatus.cancelled && job.note != null && job.note!.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          JobSubCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.description_outlined, color: z.primary, size: 28),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['jobDescriptionTitle'],
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        job.note!,
                        style: TextStyle(
                          fontSize: 15,
                          color: z.ink,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (job.status != JobStatus.cancelled && job.materialsNeeded) ...[
          const SizedBox(height: 8),
          JobSubCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.layers_outlined, color: z.primary, size: 28),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['materialsTitle'],
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      // The contract carries only a flag, not a list: never repeat the note as one.
                      Text(
                        s['materialsClarify'],
                        style: TextStyle(
                          fontSize: 15,
                          color: z.ink,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Refs 24/25: chevron to the map; an accepted job keeps one-tap directions there.
class _AddressTrailing extends StatelessWidget {
  const _AddressTrailing({required this.job, required this.onDirections});
  final Job job;
  final Future<void> Function() onDirections;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    // En route the same action sits in the route action row above the card (ref 29).
    if (job.status == JobStatus.accepted && hasDestination(job)) {
      return IconButton(
        key: const Key('job-directions'),
        tooltip: Strings.of(context)['openDirections'],
        onPressed: onDirections,
        icon: Icon(Icons.directions_outlined, color: z.primary),
      );
    }
    final icon = job.status == JobStatus.cancelled ? Icons.map_outlined : Icons.chevron_right;
    return Icon(icon, color: z.muted, size: 26);
  }
}

