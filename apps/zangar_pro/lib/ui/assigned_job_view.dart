import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_map_screen.dart';
import 'strings.dart';
import 'today_job_card.dart' show clockOf;

/// A fresh assignment before the answer (Figma V3.1 `127:202765`): what, when, where, the client's photos and words.
class AssignedJobView extends StatelessWidget {
  const AssignedJobView({
    super.key,
    required this.job,
    required this.photos,
    required this.onDirections,
    required this.onCall,
  });
  final Job job;
  final Widget photos;
  final Future<void> Function() onDirections;
  final Future<void> Function() onCall;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final note = job.note?.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _Chip(key: const Key('job-status'), label: s['jobAssignedToYou']),
        ),
        const SizedBox(height: 12),
        Text(
          job.serviceTitle,
          style: TextStyle(fontFamily: 'Manrope', fontSize: 28, fontWeight: FontWeight.w800, color: z.ink, height: 1.2),
        ),
        const SizedBox(height: 16),
        _Fact(icon: Icons.calendar_today_outlined, title: _when(s), subtitle: _length(s)),
        const SizedBox(height: 12),
        _Fact(
          key: const Key('job-map-open'),
          icon: Icons.location_on_outlined,
          title: job.address,
          titleKey: const Key('job-address'),
          subtitle: job.customerName,
          subtitleKey: const Key('job-customer'),
          // Not in the mockup: without coordinates the map screen has no client card, so the call stays here.
          action: job.customerName == null
              ? null
              : IconButton(
                  key: const Key('job-call'),
                  tooltip: s['callCustomer'],
                  onPressed: onCall,
                  icon: Icon(Icons.call_outlined, color: z.primary),
                ),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => JobMapScreen(job: job, onDirections: onDirections, onCall: onCall),
            ),
          ),
        ),
        photos,
        if (note != null && note.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            '«$note»',
            key: const Key('job-note'),
            style: TextStyle(fontSize: 15, color: z.ink, height: 1.35),
          ),
        ],
        if (job.materialsNeeded) ...[
          const SizedBox(height: 12),
          // The contract carries only a flag, not a list.
          Container(
            key: const Key('job-materials'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: z.neutral.bg, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Icon(Icons.layers_outlined, size: 20, color: z.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${s['materialsTitle']}. ${s['materialsClarify']}',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: z.ink),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// «Today, 14:00», or the day itself.
  String _when(Strings s) {
    final now = CityTime.now();
    final slot = job.slot;
    final today = slot.year == now.year && slot.month == now.month && slot.day == now.day;
    return '${today ? s['todaySection'] : formatDayLong(s.lang, slot)}, ${clockOf(slot)}';
  }

  /// How long the slot is; nothing when the end is unknown.
  String? _length(Strings s) {
    final end = job.slotEnd;
    if (end == null) return null;
    final minutes = end.difference(job.slot).inMinutes;
    if (minutes <= 0) return null;
    final parts = [
      if (minutes >= 60) s['hoursShort'].replaceAll('{n}', '${minutes ~/ 60}'),
      if (minutes % 60 != 0) s['minutesShort'].replaceAll('{n}', '${minutes % 60}'),
    ];
    return s['jobSlotLength'].replaceAll('{d}', parts.join(' '));
  }
}

class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: z.neutral.bg, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.info_outline, size: 14, color: z.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: z.primary),
            ),
          ),
        ],
      ),
    );
  }
}

/// An icon tile with a line and a quieter one under it; a chevron when it opens something.
class _Fact extends StatelessWidget {
  const _Fact({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.titleKey,
    this.subtitleKey,
    this.onTap,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Key? titleKey;
  final Key? subtitleKey;
  final VoidCallback? onTap;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: z.neutral.bg, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 20, color: z.ink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    key: titleKey,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: z.ink),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      key: subtitleKey,
                      style: TextStyle(fontSize: 13, color: z.muted),
                    ),
                ],
              ),
            ),
            ?action,
            if (onTap != null) Icon(Icons.chevron_right, color: z.muted),
          ],
        ),
      ),
    );
  }
}
