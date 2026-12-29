import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/control_section.dart';
import '../ui/amount_format.dart';
import '../ui/control_palette.dart';
import '../ui/section_layout.dart';
import '../ui/strings.dart';
import 'beauty_appointment_screen.dart';
import 'beauty_appointments_screen.dart';
import 'beauty_kit.dart';
import 'beauty_theme.dart';

/// Statuses of a visit that is still ahead or going on.
const _activeStatuses = ['pending', 'confirmed', 'assigned', 'accepted', 'in_progress'];

/// Design V2 dashboard of the direction, on what `GET /control/summary` and the appointment registry return. There is
/// no daily series, so the weekly chart of the reference is absent.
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

  Future<(ControlSummary, List<ControlAppointment>)> _load() async {
    final now = CityTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final summary = await widget.api.summary(from: today.subtract(Duration(days: _days - 1)), to: today);
    final waiting = widget.canReadOrders
        ? (await widget.api.appointments(status: 'pending', size: 3)).items
        : const <ControlAppointment>[];
    return (summary, waiting);
  }

  @override
  Widget build(BuildContext context) => BeautyLoad<(ControlSummary, List<ControlAppointment>)>(
        version: _days,
        load: _load,
        builder: (context, data, _) => _page(context, data.$1, data.$2),
      );

  Widget _page(BuildContext context, ControlSummary data, List<ControlAppointment> waiting) {
    final s = Strings.of(context);
    final active = _activeStatuses.fold(0, (n, status) => n + (data.byStatus[status] ?? 0));
    final attention = _Attention(data: data, waiting: waiting, api: widget.api, go: widget.go, orders: widget.canReadOrders);
    final actions = _QuickActions(go: widget.go, orders: widget.canReadOrders, admins: widget.canSeeAdmins);
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        _Hero(active: active, onAppointments: widget.canReadOrders ? () => widget.go(ControlSection.orders) : null),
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
        _Metrics(children: [
          _Metric('revenue', s['beautyRevenue'], formatTenge(data.revenue), Icons.payments_outlined,
              '${s['beautyPaid']}: ${data.confirmedPayments}'),
          _Metric('active', s['beautyActiveVisits'], groupAmount(active), Icons.assignment_outlined, s['beautyByVisitDate']),
          _Metric('new', s['beautyNewVisits'], groupAmount(data.byStatus['pending'] ?? 0), Icons.schedule,
              s['beautyStatus_pending']),
          _Metric('done', s['beautyDoneVisits'], groupAmount(data.byStatus['completed'] ?? 0), Icons.check,
              '${s['beautyStatus_no_show']}: ${data.byStatus['no_show'] ?? 0}'),
        ]),
        const SizedBox(height: ZSpace.md),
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

class _Hero extends StatelessWidget {
  const _Hero({required this.active, this.onAppointments});
  final int active;
  final VoidCallback? onAppointments;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return Container(
      key: const Key('beauty-hero'),
      padding: const EdgeInsets.all(ZSpace.md),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: controlBeautyHero, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(ZSpace.radiusLarge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(s['beautyHeroNote'], style: t.bodySmall?.copyWith(color: Colors.white70))),
              const Icon(Icons.content_cut, color: Colors.white),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Text(s['domainBeauty'], style: t.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
          Text(s['beautyOverviewNote'], style: t.bodySmall?.copyWith(color: Colors.white70)),
          const SizedBox(height: ZSpace.md),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: ZSpace.md,
            runSpacing: ZSpace.sm,
            children: [
              Text('${groupAmount(active)} ${s['beautyHeroActive']}',
                  style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
              if (onAppointments != null)
                FilledButton(
                  key: const Key('beauty-hero-appointments'),
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: controlBeautyHero.first),
                  onPressed: onAppointments,
                  child: Text('${s['beautyNavAppointments']} →'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.id, this.label, this.value, this.icon, this.note);
  final String id;
  final String label;
  final String value;
  final IconData icon;
  final String note;

  @override
  Widget build(BuildContext context) => ZCard(
        key: Key('beauty-kpi-$id'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle(context))),
                Icon(icon, size: 16, color: ZangarColors.of(context).primary),
              ],
            ),
            const SizedBox(height: ZSpace.xs),
            Text(value, maxLines: 1, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle(context)),
          ],
        ),
      );
}

/// Four in a row on desktop, two by two on phones.
class _Metrics extends StatelessWidget {
  const _Metrics({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, bounds) {
          final columns = bounds.maxWidth >= 640 ? 4 : 2;
          final width = (bounds.maxWidth - ZSpace.sm * (columns - 1)) / columns;
          return Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.sm,
            children: [for (final child in children) SizedBox(width: width, child: child)],
          );
        },
      );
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

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.go, required this.orders, required this.admins});
  final ValueChanged<ControlSection> go;
  final bool orders;
  final bool admins;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final actions = [
      if (orders) ('reviews', 'tabReviews', Icons.visibility_outlined, ControlSection.reviews),
      if (orders) ('salons', 'beautySalons', Icons.storefront_outlined, ControlSection.business),
      ('catalog', 'beautyNavCatalog', Icons.grid_view_outlined, ControlSection.catalog),
      if (admins) ('admins', 'beautyNavAdmins', Icons.verified_user_outlined, ControlSection.admins),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(context, s['beautyQuickActions']),
        _Metrics(children: [
          for (final (id, label, icon, section) in actions)
            InkWell(
              key: Key('beauty-quick-$id'),
              borderRadius: BorderRadius.circular(ZSpace.radiusLarge),
              onTap: () => go(section),
              child: Container(
                padding: const EdgeInsets.all(ZSpace.md),
                decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(ZSpace.radiusLarge)),
                child: Column(
                  children: [
                    Icon(icon, color: z.onPrimaryContainer),
                    const SizedBox(height: ZSpace.xs),
                    Text(s[label], textAlign: TextAlign.center, maxLines: 2, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
        ]),
      ],
    );
  }
}
