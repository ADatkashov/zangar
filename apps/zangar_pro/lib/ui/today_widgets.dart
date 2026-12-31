import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'strings.dart';
import 'today_job_card.dart';

/// V3.1 StageBar: five steps from «accepted» to «completed».
class TodayStageBar extends StatelessWidget {
  const TodayStageBar({super.key, required this.status});
  final JobStatus status;

  static const total = 5;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final stage = status.index.clamp(0, total);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: i < stage ? z.primary : z.skeleton,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          s['todayStage'].replaceFirst('{n}', '$stage').replaceFirst('{m}', '$total'),
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: z.muted),
        ),
      ],
    );
  }
}

/// A soft half-width action under the job card («Маршрут», «Фото»).
class TodayQuickAction extends StatelessWidget {
  const TodayQuickAction({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return FilledButton.icon(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: z.primaryContainer,
        foregroundColor: z.onPrimaryContainer,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, size: 20),
      label: Text(label, textAlign: TextAlign.center),
    );
  }
}

/// V3.1 ListRow: icon square, two lines, chevron.
class TodayRow extends StatelessWidget {
  const TodayRow({super.key, required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 66),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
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
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: z.ink),
                    ),
                    Text(subtitle, style: TextStyle(fontSize: 13, color: z.muted)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 20, color: z.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// The four figures of the day in one bordered strip; wraps on narrow screens and large text.
class TodayFigures extends StatelessWidget {
  const TodayFigures({super.key, required this.figures});
  final List<(String key, String value, String label)> figures;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: z.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: z.outline),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        runSpacing: 8,
        children: [
          for (final (key, value, label) in figures)
            MergeSemantics(
              key: Key(key),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: z.ink),
                  ),
                  Text(label, style: TextStyle(fontSize: 12, color: z.muted)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A new assignment awaiting the answer: title, when, where and who.
class TodayNewAssignment extends StatelessWidget {
  const TodayNewAssignment({super.key, required this.job, required this.when, required this.onOpen});
  final Job job;
  final String when;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final small = TextStyle(fontSize: 12, color: z.muted);
    final heading = [s['todayNewOrder'], if (job.orderNumber != null) '${s['orderWord']} №${job.orderNumber}'];
    return Material(
      color: z.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: z.outline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(heading.join(' · '), style: small),
              const SizedBox(height: 8),
              Text(
                job.serviceTitle,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: z.ink),
              ),
              const SizedBox(height: 8),
              Text([when, job.address, ?job.customerName].join(' · '), style: small),
            ],
          ),
        ),
      ),
    );
  }
}

/// The title of a next-job row, e.g. «17:00 · Установка розетки».
String rowTitle(Job job) => '${clockOf(job.slot)} · ${job.serviceTitle}';
