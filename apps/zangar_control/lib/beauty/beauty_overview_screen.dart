import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/control_section.dart';
import '../ui/amount_format.dart';
import '../ui/control_palette.dart';
import '../ui/section_layout.dart';
import '../ui/strings.dart';
import '../ui/v2_blocks.dart';
import 'beauty_appointment_screen.dart';
import 'beauty_appointments_screen.dart';
import 'beauty_kit.dart';
import 'beauty_metrics.dart';
import 'beauty_theme.dart';

/// Statuses of a visit that is still ahead or going on.
const _activeStatuses = ['pending', 'confirmed', 'assigned', 'accepted', 'in_progress'];

/// What the dashboard reads: the period summary, visits waiting for their salon and the last week by day.
typedef _Overview = (ControlSummary, List<ControlAppointment>, List<BeautyDayFigures>?);

/// Design V2 dashboard of the direction. The weekly chart is left out when the analytics cannot be read.
class BeautyOverviewScreen extends StatefulWidget {
  const BeautyOverviewScreen({
    super.key,
    required this.api,
    required this.go,
    required this.canReadOrders,
    required this.canSeeAdmins,
  });
  final BeautyControlApi api;
  final ValueChanged<ControlSection> go;
  final bool canReadOrders;
  final bool canSeeAdmins;

  @override
  State<BeautyOverviewScreen> createState() => _BeautyOverviewScreenState();
}

class _BeautyOverviewScreenState extends State<BeautyOverviewScreen> {
  int _days = 7;

  Future<_Overview> _load() async {
    final now = CityTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final summary = await widget.api.summary(from: today.subtract(Duration(days: _days - 1)), to: today);
    final waiting = widget.canReadOrders
        ? (await widget.api.appointments(status: 'pending', size: 3)).items
        : const <ControlAppointment>[];
    List<BeautyDayFigures>? week;
    try {
      week = (await widget.api.analytics(from: today.subtract(const Duration(days: 6)), to: today)).days;
    } on BeautyException {
      week = null; // The chart is secondary: the figures above must not disappear with it.
    }
    return (summary, waiting, week);
  }

  @override
  Widget build(BuildContext context) => BeautyLoad<_Overview>(
        version: _days,
        load: _load,
        builder: (context, data, _) => _page(context, data.$1, data.$2, data.$3),
      );

  Widget _page(
      BuildContext context, ControlSummary data, List<ControlAppointment> waiting, List<BeautyDayFigures>? week) {
    final s = Strings.of(context);
    final active = _activeStatuses.fold(0, (n, status) => n + (data.byStatus[status] ?? 0));
    final attention = _Attention(data: data, waiting: waiting, api: widget.api, go: widget.go, orders: widget.canReadOrders);
    final actions = QuickActions(
      title: s['beautyQuickActions'],
      keyPrefix: 'beauty-quick-',
      actions: [
        for (final (id, label, icon, section, shown) in [
          ('reviews', 'tabReviews', Icons.visibility_outlined, ControlSection.reviews, widget.canReadOrders),
          ('salons', 'beautySalons', Icons.storefront_outlined, ControlSection.business, widget.canReadOrders),
          ('catalog', 'beautyNavCatalog', Icons.grid_view_outlined, ControlSection.catalog, true),
          ('admins', 'beautyNavAdmins', Icons.verified_user_outlined, ControlSection.admins, widget.canSeeAdmins),
        ])
          if (shown) (id: id, label: s[label], icon: icon, onTap: () => widget.go(section)),
      ],
    );
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        DirectionHero(
          key: const Key('beauty-hero'),
          note: s['beautyHeroNote'],
          title: s['domainBeauty'],
          subtitle: s['beautyOverviewNote'],
          icon: Icons.content_cut,
          colors: controlBeautyHero,
          count: '${s['beautyHeroActive']}: ${groupAmount(active)}',
          actionKey: const Key('beauty-hero-appointments'),
          actionLabel: s['beautyNavAppointments'],
          onAction: widget.canReadOrders ? () => widget.go(ControlSection.orders) : null,
        ),
        const SizedBox(height: ZSpace.md),
        Wrap(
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
        const SizedBox(height: ZSpace.sm),
        BeautyMetrics(children: [
          BeautyMetric('revenue', s['beautyRevenue'], formatTenge(data.revenue), Icons.payments_outlined,
              '${s['beautyPaid']}: ${data.confirmedPayments}'),
          BeautyMetric('active', s['beautyActiveVisits'], groupAmount(active), Icons.assignment_outlined, s['beautyByVisitDate']),
          BeautyMetric('new', s['beautyNewVisits'], groupAmount(data.byStatus['pending'] ?? 0), Icons.schedule,
              s['beautyStatus_pending']),
          BeautyMetric('done', s['beautyDoneVisits'], groupAmount(data.byStatus['completed'] ?? 0), Icons.check,
              '${s['beautyStatus_no_show']}: ${data.byStatus['no_show'] ?? 0}'),
        ]),
        const SizedBox(height: ZSpace.md),
        if (week != null) ...[
          _heading(context, s['beautyWeek']),
          BeautyDayBars(days: week),
          const SizedBox(height: ZSpace.md),
        ],
        if (isCompactWidth(context)) ...[
          attention,
          const SizedBox(height: ZSpace.md),
          actions,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: attention),
              const SizedBox(width: ZSpace.md),
              Expanded(flex: 4, child: actions),
            ],
          ),
      ],
    );
  }
}

Widget _heading(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
    );

/// Visits waiting for their salon, then the counts an operator may need to look at.
class _Attention extends StatelessWidget {
  const _Attention({required this.data, required this.waiting, required this.api, required this.go, required this.orders});
  final ControlSummary data;
  final List<ControlAppointment> waiting;
  final BeautyControlApi api;
  final ValueChanged<ControlSection> go;
  final bool orders;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(context, s['beautyAttention']),
        for (final a in waiting)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: ZCard(
              padding: EdgeInsets.zero,
              child: BeautyItem(
                key: Key('beauty-waiting-${a.visit.id}'),
                icon: Icons.content_cut,
                title: a.visit.fullTitle,
                subtitle: '${a.visit.number} · ${a.salonName} · ${visitTime(a.visit.start)} · ${priceOf(s, a.visit)}',
                trailing: BeautyStatusPill(a.visit.status),
                onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
                    builder: (_) => BeautyTheme(child: BeautyAppointmentScreen(api: api, id: a.visit.id)))),
              ),
            ),
          ),
        for (final (id, label, count, section, icon) in [
          ('reviews', 'beautyUnpublished', data.unpublishedReviews, ControlSection.reviews, Icons.star_outline),
          ('salons', 'beautyRestrictedSalons', data.suspendedSalons, ControlSection.business, Icons.storefront_outlined),
          ('specialists', 'beautyRestrictedSpecialists', data.suspendedSpecialists, ControlSection.business,
              Icons.badge_outlined),
          ('services', 'beautyRestrictedServices', data.suspendedServices, ControlSection.business,
              Icons.inventory_2_outlined),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: ZCard(
              padding: EdgeInsets.zero,
              child: BeautyItem(
                key: Key('beauty-attention-$id'),
                icon: icon,
                title: s[label],
                subtitle: '',
                trailing: Text(groupAmount(count), style: const TextStyle(fontWeight: FontWeight.w800)),
                onTap: orders ? () => go(section) : null,
              ),
            ),
          ),
      ],
    );
  }
}
