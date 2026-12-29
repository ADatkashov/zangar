import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/control_section.dart';
import '../ui/amount_format.dart';
import '../ui/control_palette.dart';
import '../ui/section_layout.dart';
import '../ui/strings.dart';
import 'beauty_kit.dart';

/// Dashboard of the Beauty direction: only what `GET /control/summary` returns for the chosen period. It has no daily
/// series and no category breakdown, so the chart and "popular categories" of the reference are absent.
class BeautyOverviewScreen extends StatefulWidget {
  const BeautyOverviewScreen({super.key, required this.api, required this.go});
  final BeautyControlApi api;
  final ValueChanged<ControlSection> go;

  @override
  State<BeautyOverviewScreen> createState() => _BeautyOverviewScreenState();
}

class _BeautyOverviewScreenState extends State<BeautyOverviewScreen> {
  int _days = 7;

  Future<ControlSummary> _load() {
    final now = CityTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return widget.api.summary(from: today.subtract(Duration(days: _days - 1)), to: today);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: 'Beauty', subtitle: s['beautyOverviewNote']),
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: Wrap(
            spacing: ZSpace.sm,
            children: [
              for (final (days, key) in const [(1, 'periodToday'), (7, 'periodWeek'), (30, 'periodMonth')])
                ChoiceChip(
                  key: Key('beauty-period-$days'),
                  label: Text(s[key]),
                  selected: _days == days,
                  onSelected: (_) => setState(() => _days = days),
                ),
            ],
          ),
        ),
        Expanded(
          child: BeautyLoad<ControlSummary>(
            version: _days,
            load: _load,
            builder: (context, data, reload) => _Body(data: data, go: widget.go),
          ),
        ),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.data, required this.go});
  final ControlSummary data;
  final ValueChanged<ControlSection> go;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final noShows = data.byStatus['no_show'] ?? 0;
    final average = data.confirmedPayments == 0 ? null : (data.revenue / data.confirmedPayments).round();
    final rate = data.appointments == 0 ? '—' : '${(noShows * 100 / data.appointments).toStringAsFixed(1)}%';
    final statuses = _Panel(
      title: s['beautyStatuses'],
      children: [
        for (final status in BeautyStatusPill.values)
          if ((data.byStatus[status] ?? 0) > 0)
            _CountLine(key: Key('beauty-status-$status'), leading: BeautyStatusPill(status), count: data.byStatus[status]!),
        if (data.appointments == 0) Text(s['beautyNoAppointments'], style: mutedStyle(context)),
      ],
    );
    final attention = _Panel(
      title: s['beautyAttention'],
      children: [
        _CountLine(
          key: const Key('beauty-attention-reviews'),
          leading: Text(s['beautyUnpublished']),
          count: data.unpublishedReviews,
          onTap: () => go(ControlSection.reviews),
        ),
        for (final (key, label, count) in [
          ('salons', 'beautyRestrictedSalons', data.suspendedSalons),
          ('specialists', 'beautyRestrictedSpecialists', data.suspendedSpecialists),
          ('services', 'beautyRestrictedServices', data.suspendedServices),
        ])
          _CountLine(
            key: Key('beauty-attention-$key'),
            leading: Text(s[label]),
            count: count,
            onTap: () => go(ControlSection.business),
          ),
      ],
    );
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        KpiStrip(
          children: [
            zKpiTile(context, 'beauty-kpi-appointments', s['beautyNavAppointments'], groupAmount(data.appointments),
                Icons.event_outlined, controlViolet, note: s['beautyByVisitDate']),
            zKpiTile(context, 'beauty-kpi-salons', s['beautySalons'], groupAmount(data.salons), Icons.business_outlined,
                controlViolet, note: '${s['beautyRestricted']}: ${data.suspendedSalons}'),
            zKpiTile(context, 'beauty-kpi-average', s['beautyAverage'], average == null ? '—' : formatTenge(average),
                Icons.account_balance_wallet_outlined, controlViolet,
                note: '${s['beautyPaid']}: ${data.confirmedPayments}'),
            zKpiTile(context, 'beauty-kpi-noshow', s['beautyNoShows'], rate, Icons.schedule, controlViolet,
                note: '$noShows ${s['beautyOf']} ${data.appointments}'),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        if (isCompactWidth(context)) ...[
          statuses,
          const SizedBox(height: ZSpace.md),
          attention,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(child: statuses), const SizedBox(width: ZSpace.md), Expanded(child: attention)],
          ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: ZSpace.sm),
            for (final (i, child) in children.indexed) ...[if (i > 0) const Divider(height: 1), child],
          ],
        ),
      );
}

class _CountLine extends StatelessWidget {
  const _CountLine({super.key, required this.leading, required this.count, this.onTap});
  final Widget leading;
  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ZSpace.minTarget),
          child: Row(
            children: [
              Expanded(child: Align(alignment: Alignment.centerLeft, child: leading)),
              Text(groupAmount(count), style: const TextStyle(fontWeight: FontWeight.w700)),
              if (onTap != null) const Icon(Icons.chevron_right, size: 18),
            ],
          ),
        ),
      );
}
