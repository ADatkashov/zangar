import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'availability_hero.dart';
import 'kit.dart';
import 'strings.dart';
import 'v2.dart';
import 'visit_card.dart';
import 'week_chart.dart';
import 'workspaces.dart';

typedef _Home = ({ProProfile me, List<Appointment> visits});

/// «Главная»: availability, today in numbers, the next or current work, quick actions, the week and what is coming.
class BeautyHomeTab extends StatelessWidget {
  const BeautyHomeTab({
    super.key,
    required this.beauty,
    required this.openTab,
    required this.openSchedule,
    required this.openReviews,
  });
  final BeautyWorkspace beauty;

  /// Switches the shell to another tab (1 bookings, 3 income).
  final ValueChanged<int> openTab;
  final VoidCallback openSchedule;
  final VoidCallback openReviews;

  Future<_Home> _load() async {
    final (me, visits) = await (beauty.api.me(), beauty.api.appointments()).wait;
    return (me: me, visits: visits);
  }

  @override
  Widget build(BuildContext context) => BeautyLoad<_Home>(load: _load, changes: beauty.changes, builder: _body);

  Widget _body(BuildContext context, _Home data, Future<void> Function() reload) {
    final s = BeautyStrings.of(context);
    final today = dateOf(CityTime.now());
    final ahead = [
      for (final v in data.visits)
        if (!Appointment.closed.contains(v.status) && !dateOf(v.start).isBefore(today)) v,
    ];
    final fresh = [
      for (final v in ahead)
        if (v.status == 'assigned') v,
    ];
    final current = [
      for (final v in data.visits)
        if (v.status == 'in_progress' || v.status == 'accepted') v,
    ];
    final work = (fresh.isNotEmpty ? fresh : current).take(2).toList();
    return BeautyList(
      children: [
        if (data.me.restricted) ...[BeautyNote(s['restricted']), const SizedBox(height: 10)],
        AvailabilityHero(beauty: beauty, me: data.me, onChanged: reload),
        BeautySection(s['today']),
        _metrics(s, data.visits, today, current.length, fresh.length),
        BeautySection(
          s[fresh.isNotEmpty ? 'nextVisit' : 'currentWork'],
          link: s['seeAll'],
          linkKey: const Key('see-all'),
          onLink: () => openTab(1),
        ),
        if (work.isEmpty) BeautyEmpty(s['noVisitsYet']),
        for (final v in work) VisitCard(beauty: beauty, visit: v),
        BeautySection(s['quick']),
        _quick(context, s),
        BeautySection(s['myWeek'], link: s['more'], onLink: () => openTab(3)),
        WeekChart(data.visits),
        if (ahead.isNotEmpty) ...[
          BeautySection(s['upcomingTime']),
          for (final v in ahead.take(3))
            BeautyItem(
              key: Key('upcoming-${v.id}'),
              title: '${clock(v.start)} · ${v.fullTitle}',
              subtitle: '${dayLabel(s.lang, v.start)} · ${s.status(v.status)}',
              onTap: () => openVisit(context, beauty, v.id),
            ),
        ],
      ],
    );
  }

  Widget _metrics(BeautyStrings s, List<Appointment> visits, DateTime today, int active, int fresh) {
    final todays = visitsOn(visits, today);
    return BeautyMetricGrid([
      BeautyMetric(
        label: s['kpiPaid'],
        value: price(s, false, paidSum(todays)),
        hint: s['kpiPaidHint'],
        icon: Icons.account_balance_wallet_outlined,
      ),
      BeautyMetric(label: s['kpiActive'], value: '$active', hint: s['kpiActiveHint'], icon: Icons.assignment_outlined),
      BeautyMetric(label: s['kpiNew'], value: '$fresh', hint: s['kpiNewHint'], icon: Icons.schedule),
      BeautyMetric(
        label: s['kpiDone'],
        value: '${todays.where((v) => v.status == 'completed').length}',
        hint: s['kpiDoneHint'],
        icon: Icons.check,
      ),
    ]);
  }

  Widget _quick(BuildContext context, BeautyStrings s) {
    final z = ZangarColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (key, icon, label, action)) in [
          ('quick-schedule', Icons.calendar_today_outlined, s['quickSchedule'], openSchedule),
          ('quick-income', Icons.account_balance_wallet_outlined, s['tabIncome'], () => openTab(3)),
          ('quick-reviews', Icons.star_outline, s['reviews'], openReviews),
        ].indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: BeautyCard(
              key: Key(key),
              onTap: action,
              child: Column(
                children: [
                  Icon(icon, color: z.primary),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: z.ink),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
