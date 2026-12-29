import 'package:material_ui/material_ui.dart';

import '../jobs/models.dart';
import 'dashboard_cards.dart';
import 'dashboard_summary.dart';
import 'pro_kit.dart';
import 'strings.dart';
import 'v2.dart';

/// «Сегодня»: the four figures of the home tab, all from the specialist's own orders.
class DashboardToday extends StatelessWidget {
  const DashboardToday({super.key, required this.day, required this.income});
  final DashboardDay day;

  /// Confirmed payments of today; null when they could not be read, shown as a dash.
  final int? income;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    V2Metric tile(String key, String label, String value, String hint, IconData icon) =>
        V2Metric(key: Key(key), label: s[label], value: value, hint: s[hint], icon: icon);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V2Section(s['todaySection']),
        V2MetricGrid([
          tile(
            'summary-income',
            'paymentsToday',
            income == null ? '—' : ProKit.money(income!),
            'incomeOperationsHint',
            Icons.account_balance_wallet_outlined,
          ),
          tile('summary-inwork', 'inWorkCount', '${day.inWorkToday}', 'inWorkHint', Icons.assignment_outlined),
          tile('summary-assigned', 'assignedCount', '${day.assignedToday}', 'assignedHint', Icons.schedule),
          tile('summary-done', 'doneTodayCount', '${day.doneToday}', 'doneHint', Icons.check),
        ]),
      ],
    );
  }
}

/// «Текущая работа»: the soonest open orders, or the highlighted new assignment.
class DashboardCurrentWork extends StatelessWidget {
  const DashboardCurrentWork({
    super.key,
    required this.jobs,
    required this.detailed,
    required this.onViewAll,
    required this.onOpen,
  });
  final List<Job> jobs;
  final bool detailed;
  final VoidCallback? onViewAll;
  final ValueChanged<Job> onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V2Section(
          s['currentWork'],
          link: onViewAll == null ? null : s['viewAll'],
          linkKey: const Key('summary-view-all'),
          onLink: onViewAll,
        ),
        if (jobs.isEmpty) V2Empty(s['noJobsToday']),
        for (var i = 0; i < jobs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DashboardNextJobCard(
              key: i == 0 ? const Key('next-job-card') : Key('current-job-${jobs[i].id}'),
              job: jobs[i],
              s: s,
              detailed: detailed,
              onOpen: () => onOpen(jobs[i]),
            ),
          ),
      ],
    );
  }
}
