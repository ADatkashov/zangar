import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';

/// "Сегодня, 21 янв." / "Вчера, 20 янв." / "21 янв." (the reschedule screen).
String relativeDay(Strings s, DateTime t) {
  final word = _dayWord(s, t);
  final date = formatDay(s.lang, t);
  return word == null ? date : '$word, $date';
}

String? _dayWord(Strings s, DateTime t) {
  final now = CityTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return switch (DateTime(t.year, t.month, t.day).difference(today).inDays) {
    0 => s['periodToday'],
    1 => s['periodTomorrow'],
    -1 => s['periodYesterday'],
    _ => null,
  };
}

String hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

ZV31Tone _tone(JobStatus status) => switch (status) {
  JobStatus.assigned => ZV31Tone.warning,
  JobStatus.completed => ZV31Tone.success,
  JobStatus.cancelled => ZV31Tone.neutral,
  _ => ZV31Tone.info,
};

/// `V3/OrderCard` of the Orders tab. An open job shows its time, with «day · number · address» under the service; a
/// finished one shows its date and the number. The whole card opens the job, where the actions are.
class ProJobCard extends StatelessWidget {
  const ProJobCard({super.key, required this.job, required this.statusLabel, required this.onTap});
  final Job job;
  final String statusLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final finished = job.status == JobStatus.completed || job.status == JobStatus.cancelled;
    final number = job.orderNumber == null ? null : '№${job.orderNumber}';
    final meta = finished
        ? (number ?? job.address)
        : [_dayWord(s, job.slot) ?? formatDay(s.lang, job.slot), ?number, job.address].join(' · ');
    return ZV31OrderCard(
      status: ZV31StatusTag(statusLabel, tone: _tone(job.status), showIcon: false),
      time: finished ? formatDay(s.lang, job.slot) : hhmm(job.slot),
      title: job.serviceTitle,
      meta: meta,
      onTap: onTap,
    );
  }
}
