import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// "Сегодня, 21 янв." / "Вчера, 20 янв." / "21 янв." (the reference list rows).
String relativeDay(Strings s, DateTime t) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final d = DateTime(t.year, t.month, t.day).difference(today).inDays;
  final date = formatDay(s.lang, t);
  return switch (d) {
    0 => '${s['periodToday']}, $date',
    1 => '${s['periodTomorrow']}, $date',
    -1 => '${s['periodYesterday']}, $date',
    _ => date,
  };
}

String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Order row of the reference (refs 16-19): order number, service with wrench, address on the left;
/// status pill, date and time on the right; chevron. The customer's name is deliberately absent (Pro never sees it).
class ProJobCard extends StatelessWidget {
  const ProJobCard({super.key, required this.job, required this.statusLabel, required this.onTap});
  final Job job;
  final String statusLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fresh = job.status == JobStatus.assigned;
    final bg = fresh ? (dark ? ProPalette.tileDark : const Color(0xFFDDF4E6)) : z.card;
    final numberText = job.orderNumber == null ? null : '№ ${job.orderNumber}';
    final base = TextStyle(fontSize: 14, height: 1.25, color: z.ink);
    Widget fact(IconData icon, String text, {Color? color, bool maxOne = false}) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: color ?? z.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(text, maxLines: maxOne ? 1 : 2, overflow: TextOverflow.ellipsis, style: base)),
        ],
      ),
    );
    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (numberText != null)
          Text(numberText, style: TextStyle(fontFamily: 'Manrope', fontSize: 17, fontWeight: FontWeight.w800, color: z.ink, height: 1.2)),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.build_outlined, size: 20, color: z.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  job.serviceTitle,
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 15.5, fontWeight: FontWeight.w800, color: z.ink, height: 1.25),
                ),
              ),
            ],
          ),
        ),
        fact(Icons.location_on_outlined, job.address),
      ],
    );
    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProStatusPill(status: job.status, label: statusLabel),
        const SizedBox(height: 4),
        fact(Icons.calendar_today_outlined, relativeDay(s, job.slot), maxOne: true),
        fact(Icons.schedule_outlined, hhmm(job.slot), maxOne: true),
      ],
    );
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(18),
      elevation: fresh ? 0 : 1,
      shadowColor: Colors.black.withValues(alpha: 0.12),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 14),
          child: LayoutBuilder(
            builder: (context, c) {
              final narrow = c.maxWidth < 380;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: narrow
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              left,
                              const SizedBox(height: 8),
                              right,
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 11, child: left),
                              const SizedBox(width: 8),
                              Expanded(flex: 9, child: right),
                            ],
                          ),
                  ),
                  Icon(Icons.chevron_right, size: 28, color: z.ink.withValues(alpha: 0.6)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
