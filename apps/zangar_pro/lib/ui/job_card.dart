import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// "Сегодня, 21 янв." / "Вчера, 20 янв." / "21 янв." (the reference list rows).
String relativeDay(Strings s, DateTime t) {
  final now = CityTime.now();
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

String hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Design V2 order card for every list of Pro: tool tile, order number with the status pill, service, «client · time ·
/// day», address, and the list's own action underneath. There is no price in the specialist's job, so none is drawn.
enum ProJobCardVariant { standard, fresh, active, history }

class ProJobCard extends StatelessWidget {
  const ProJobCard({
    super.key,
    required this.job,
    required this.statusLabel,
    required this.onTap,
    this.variant = ProJobCardVariant.standard,
  });
  final ProJobCardVariant variant;
  final Job job;
  final String statusLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final s = Strings.of(context);
    final when = [
      if (job.customerName != null) job.customerName!,
      formatTimeRange(job.slot, job.slotEnd),
      relativeDay(s, job.slot),
    ].join(' · ');
    final muted = TextStyle(fontSize: 12.5, height: 1.3, color: z.muted);
    return Material(
      color: z.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: z.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _tile(context),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(job.orderNumber == null ? '' : '№ ${job.orderNumber}', style: muted),
                              ProStatusPill(status: job.status, label: statusLabel),
                            ],
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          job.serviceTitle,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: z.ink, height: 1.3),
                        ),
                        const SizedBox(height: 2),
                        Text(when, style: muted),
                        Text(job.address, maxLines: 2, overflow: TextOverflow.ellipsis, style: muted),
                      ],
                    ),
                  ),
                ],
              ),
              ...switch (variant) {
                ProJobCardVariant.fresh => [const SizedBox(height: 10), _freshActions(context)],
                ProJobCardVariant.active => [const SizedBox(height: 10), _activeAction(context)],
                _ => const <Widget>[],
              },
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context) {
    final z = ZangarColors.of(context);
    final cancelled = job.status == JobStatus.cancelled;
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: cancelled ? z.danger.withValues(alpha: .1) : z.primaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        cancelled ? Icons.cancel_outlined : Icons.handyman_outlined,
        size: 22,
        color: cancelled ? z.danger : z.primary,
      ),
    );
  }

  ButtonStyle _button(ZangarColors z, {required bool soft}) => FilledButton.styleFrom(
    minimumSize: const Size.fromHeight(44),
    backgroundColor: soft ? z.primaryContainer : z.primary,
    foregroundColor: soft ? z.primary : z.onPrimary,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: const TextStyle(fontFamily: zV31FontFamily, fontSize: 14, fontWeight: FontWeight.w800),
  );

  /// Both buttons open the order: the confirmation dialog and the server state machine live on the details screen.
  Widget _freshActions(BuildContext context) {
    final z = ZangarColors.of(context);
    final s = Strings.of(context);
    return Row(
      children: [
        Expanded(
          child: FilledButton(
            key: Key('job-open-${job.id}'),
            onPressed: onTap,
            style: _button(z, soft: true),
            child: Text(s['jobOpen']),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton(
            key: Key('job-confirm-${job.id}'),
            onPressed: onTap,
            style: _button(z, soft: false),
            child: Text(s['confirm']),
          ),
        ),
      ],
    );
  }

  Widget _activeAction(BuildContext context) {
    final z = ZangarColors.of(context);
    final s = Strings.of(context);
    final (String text, IconData icon) = switch (job.status) {
      JobStatus.enRoute => (s['jobOpenRoute'], Icons.navigation),
      JobStatus.arrived => (s['start'], Icons.play_arrow_rounded),
      JobStatus.inProgress => (s['complete'], Icons.check_circle),
      _ => (s['jobOpen'], Icons.chevron_right),
    };
    return FilledButton.icon(
      key: Key('job-action-${job.id}'),
      onPressed: onTap,
      icon: Icon(icon, size: 20),
      label: Text(text),
      style: _button(z, soft: job.status == JobStatus.inProgress),
    );
  }
}
