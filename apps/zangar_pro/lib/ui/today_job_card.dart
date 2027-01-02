import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_status.dart';
import 'strings.dart';

/// V3.1 JobCard: the one current job of the Today screen. Only what the job returned.
class TodayJobCard extends StatelessWidget {
  const TodayJobCard({super.key, required this.job, required this.onOpen, required this.onCall, required this.onChat, this.unread = 0, this.details = false, this.onMap});

  /// The address opens the point on a map.
  final VoidCallback? onMap;

  /// On the job's own screen: a plain status line, the whole slot and no note (it has its own block there).
  final bool details;
  final Job job;
  final VoidCallback onOpen;
  final VoidCallback? onCall;

  /// Null where the app has no chat (the button is absent, never dead).
  final VoidCallback? onChat;

  /// Unread messages shown on the chat button.
  final int unread;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final working = job.status == JobStatus.inProgress;
    // On Today a job in work is compact; its own screen keeps the whole card (9625:87162).
    final compact = working && !details;
    final started = job.startedAt;
    final status = working && started != null
        ? s['todayWorkingSince'].replaceFirst('{t}', clockOf(started))
        : statusLabel(s, job.status);
    final name = job.customerName;
    final note = details ? null : job.note;
    final buttons = [
      if (onChat != null)
        _RoundButton(
          key: const Key('today-chat'),
          icon: Icons.chat_bubble_outline,
          label: s['todayChat'],
          badge: unread,
          onTap: onChat!,
        ),
      if (onCall != null)
        _RoundButton(
          key: const Key('today-call'),
          icon: Icons.phone_outlined,
          label: s['callCustomer'],
          onTap: onCall!,
        ),
    ];
    return Material(
      color: z.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: z.primary, width: 1.5),
      ),
      child: InkWell(
        key: const Key('today-job-open'),
        borderRadius: BorderRadius.circular(12),
        onTap: onOpen,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: details ? 16 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (details)
                    KeyedSubtree(
                      key: const Key('job-status'),
                      child: Text(
                        job.orderNumber == null ? status : '$status · №${job.orderNumber}',
                        style: TextStyle(fontSize: 13, color: z.muted),
                      ),
                    )
                  else
                    TodayTag(status),
                  if (!details && job.orderNumber != null)
                    Text('${s['orderWord']} №${job.orderNumber}  ›', style: TextStyle(fontSize: 13, color: z.muted)),
                ],
              ),
              const SizedBox(height: 8),
              // A job of another day must say so: the time alone would read as today.
              if (details && !_isToday(job.slot))
                Text(
                  formatDayLong(s.lang, job.slot),
                  key: const Key('job-date'),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: z.ink),
                ),
              if (!compact)
                // One line at any text size: the time shrinks to the card instead of breaking apart.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    [clockOf(job.slot), if (details && job.slotEnd != null) clockOf(job.slotEnd!)].join('–'),
                    style: TextStyle(fontSize: 46, height: 1.1, fontWeight: FontWeight.w700, color: z.ink),
                  ),
                ),
              Text(
                job.serviceTitle,
                style: TextStyle(fontSize: 19, height: 1.25, fontWeight: FontWeight.w700, color: z.ink),
              ),
              const SizedBox(height: 8),
              if (compact)
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(job.address, style: TextStyle(fontSize: 15, color: z.ink)),
                          if (name != null) Text(name, style: TextStyle(fontSize: 13, color: z.muted)),
                        ],
                      ),
                    ),
                    for (final b in buttons) ...[const SizedBox(width: 8), b],
                  ],
                )
              else ...[
                // With a map point the address is a 48 px target, which already gives the space around it.
                InkWell(
                  key: onMap == null ? null : const Key('map-show'),
                  onTap: onMap,
                  child: ConstrainedBox(
                    // A full touch target, so a near miss does not open the client instead.
                    constraints: BoxConstraints(minHeight: onMap == null ? 0 : 48),
                    child: Row(
                  children: [
                    Icon(Icons.location_on_outlined, size: 20, color: z.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(job.address, key: const Key('job-address'), style: TextStyle(fontSize: 15, color: z.ink)),
                    ),
                  ],
                ),
                ),
                ),
                if (onMap == null) const SizedBox(height: 8),
                Divider(height: 1, color: z.outline),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (name != null) ...[
                      ExcludeSemantics(
                        child: CircleAvatar(
                          radius: 20,
                          backgroundColor: z.primaryContainer,
                          child: Text(
                            initialsOf(name),
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: z.onPrimaryContainer),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name ?? s['customer'],
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: z.ink),
                          ),
                          if (note != null && note.isNotEmpty)
                            Text(
                              note,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: z.muted),
                            ),
                        ],
                      ),
                    ),
                    for (final b in buttons) ...[const SizedBox(width: 8), b],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({super.key, required this.icon, required this.label, required this.onTap, this.badge = 0});
  final int badge;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return IconButton(
      onPressed: onTap,
      tooltip: label,
      style: IconButton.styleFrom(backgroundColor: z.neutral.bg, fixedSize: const Size(48, 48)),
      icon: Badge.count(count: badge, isLabelVisible: badge > 0, child: Icon(icon, color: z.primary)),
    );
  }
}

/// The soft status tag of V3.1: icon and word.
class TodayTag extends StatelessWidget {
  const TodayTag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.info_outline, size: 14, color: z.onPrimaryContainer),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: z.onPrimaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

bool _isToday(DateTime t) {
  final now = CityTime.now();
  return t.year == now.year && t.month == now.month && t.day == now.day;
}

String clockOf(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String initialsOf(String name) => name
    .split(RegExp(r'\s+'))
    .where((part) => part.isNotEmpty)
    .take(2)
    .map((part) => part.characters.first.toUpperCase())
    .join();
