import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_map_screen.dart';
import 'job_maps.dart';
import 'pro_chrome.dart';
import 'job_status.dart' show statusLabel;
import 'strings.dart';

/// Ref 21: a fresh assignment as one single card — order header, client row,
/// date/address facts, a map strip opening the route screen and the description;
/// [AssignedActions] sit under the card in the bottom bar.
class AssignedJobCard extends StatelessWidget {
  const AssignedJobCard({
    super.key,
    required this.job,
    required this.busy,
    required this.onDirections,
    required this.onCall,
  });
  final Job job;
  final bool busy;
  final Future<void> Function() onDirections;
  final Future<void> Function() onCall;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final t = Theme.of(context).textTheme;
    void openMap() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            JobMapScreen(job: job, onDirections: onDirections, onCall: onCall),
      ),
    );
    Widget fact(
      IconData icon,
      String label,
      String value, {
      Key? valueKey,
      Widget? trailing,
      VoidCallback? onTap,
      Key? tapKey,
    }) {
      final row = Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.only(top: 8),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: z.outline.withValues(alpha: 0.5)))),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: z.primary, size: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: t.bodyMedium?.copyWith(color: z.muted)),
                  Text(
                    value,
                    key: valueKey,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: z.ink,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: ZSpace.sm),
              trailing,
            ],
          ],
        ),
      );
      if (onTap == null) return row;
      return InkWell(
        key: tapKey,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: row,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    job.orderNumber == null
                        ? job.serviceTitle
                        : s['orderNumberTitle'].replaceAll(
                            '{n}',
                            job.orderNumber!,
                          ),
                    key: const Key('job-order-number'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: z.ink,
                    ),
                  ),
                ),
                const SizedBox(width: ZSpace.sm),
                Flexible(
                  child: ProStatusPill(
                    key: const Key('job-status'),
                    status: job.status,
                    label: statusLabel(s, job.status),
                    big: true,
                  ),
                ),
              ],
            ),
            if (job.orderNumber != null) ...[
              const SizedBox(height: 2),
              Text(
                job.serviceTitle,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: z.ink,
                  height: 1.25,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Divider(height: 1, color: z.outline.withValues(alpha: 0.5)),
        if (job.customerName != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: ProPalette.tile(dark),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.person, color: z.primary, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.customerName!,
                        key: const Key('job-customer'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                          height: 1.25,
                        ),
                      ),
                      Text(
                        s['customer'],
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  key: const Key('job-call'),
                  borderRadius: BorderRadius.circular(14),
                  onTap: busy ? null : onCall,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ProPalette.tile(dark),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.call_outlined,
                      color: z.primary,
                      size: 24,
                    ),
                  ),
                ),
                // The mock's chat circle has no consumer↔Pro chat contract.
              ],
            ),
          ),
        fact(
          Icons.calendar_today_outlined,
          s['dateAndTime'],
          formatSlotRange(s.lang, job.slot, job.slotEnd),
        ),
        fact(
          Icons.location_on_outlined,
          s['addressShort'],
          job.address,
          valueKey: const Key('job-address'),
          trailing: Icon(Icons.chevron_right, color: z.muted, size: 24),
          onTap: openMap,
          tapKey: const Key('job-map-open'),
        ),
        const SizedBox(height: 8),
        InkWell(
          key: const Key('job-map-strip'),
          borderRadius: BorderRadius.circular(14),
          onTap: openMap,
          child: Container(
            height: 80,
            decoration: BoxDecoration(
              color: ProPalette.tile(dark),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Stack(
              children: [
                Center(
                  child: Icon(Icons.location_on, color: z.primary, size: 44),
                ),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: z.card,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.map_outlined, color: z.primary, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          s['openOnMap'],
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: z.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        JobMapButtons(job: job),
        if (job.note != null && job.note!.trim().isNotEmpty) _JobNote(job.note!),
      ],
    );
  }
}

/// Ref 21: accept / decline pinned under the card.
class AssignedActions extends StatelessWidget {
  const AssignedActions({super.key, required this.busy, required this.onAccept, required this.onDecline});
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          key: const Key('action-accept'),
          onPressed: busy ? null : onAccept,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            backgroundColor: const Color(0xFF028156),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: t.labelLarge?.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: Text(s['accept']),
        ),
        const SizedBox(height: ZSpace.sm),
        OutlinedButton(
          key: const Key('action-decline'),
          onPressed: busy ? null : onDecline,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            foregroundColor: z.primary,
            side: BorderSide(color: z.primary.withValues(alpha: 0.5)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(s['decline']),
        ),
      ],
    );
  }
}

class _JobNote extends StatelessWidget {
  const _JobNote(this.note);
  final String note;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.description_outlined, color: z.primary, size: 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['jobDescriptionTitle'],
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      ),
                      Text(
                        note,
                        style: t.bodyLarge?.copyWith(
                          fontSize: 15.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
  }
}
