import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_status.dart' show statusLabel;
import 'pro_chrome.dart';
import 'strings.dart';

/// Selected-day order row of refs 56/58. [monthStyle] (ref 56): time column, tile, number,
/// service, address on a white card. Week style (ref 58): tinted card, number, service and
/// time range (the reference shows no address there).
class ScheduleDayRow extends StatelessWidget {
  const ScheduleDayRow({
    super.key,
    required this.job,
    required this.onTap,
    this.monthStyle = false,
  });
  final Job job;
  final VoidCallback onTap;
  final bool monthStyle;

  static bool _isDone(JobStatus status) =>
      status == JobStatus.completed || status == JobStatus.inProgress;

  /// Schedule green and blue for icons and dots: the light-theme shades vanish on dark tiles.
  static Color green(bool dark) => dark ? const Color(0xFF4FD8A0) : const Color(0xFF007048);
  static Color blue(bool dark) => dark ? const Color(0xFF8AB4F8) : const Color(0xFF2663BC);

  /// Icon and rail-dot colour of an order.
  static Color accent(JobStatus status, {required bool dark}) => _isDone(status) ? green(dark) : blue(dark);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final done = _isDone(job.status);
    final tile = done
        ? (dark ? const Color(0xFF173325) : const Color(0xFFE3F6EB))
        : (dark ? const Color(0xFF1B2A4A) : const Color(0xFFE5EFFB));
    final fg = accent(job.status, dark: dark);
    final number = job.orderNumber;
    return Material(
      color: monthStyle ? z.card : tile,
      borderRadius: BorderRadius.circular(monthStyle ? 14 : 12),
      elevation: monthStyle ? 0.5 : 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(monthStyle ? 14 : 12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (monthStyle) ...[
                SizedBox(
                  width: 56,
                  child: Text(
                    formatTimeRange(
                      job.slot,
                      job.slotEnd,
                    ).replaceFirst(RegExp(r'\s*[–-]\s*'), ' –\n'),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: z.ink,
                      height: 1.25,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: monthStyle ? tile : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.build_outlined, color: fg, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            number ?? job.serviceTitle,
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: z.ink,
                            ),
                          ),
                          ProStatusPill(
                            status: job.status,
                            label: statusLabel(s, job.status),
                          ),
                        ],
                      ),
                    ),
                    if (number != null)
                      Text(
                        job.serviceTitle,
                        style: TextStyle(fontSize: 14, color: z.ink),
                      ),
                    const SizedBox(height: 2),
                    if (!monthStyle)
                      _meta(
                        z,
                        Icons.schedule_outlined,
                        formatTimeRange(job.slot, job.slotEnd),
                      )
                    else
                      _meta(z, Icons.location_on_outlined, job.address),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _meta(ZangarColors z, IconData icon, String text) => Row(
    children: [
      Icon(icon, size: 15, color: z.muted),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13, color: z.muted),
        ),
      ),
    ],
  );
}
