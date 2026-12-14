import 'biz_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'strings.dart';

/// Per-specialist server statistics for the whole team, best completed first.
/// Reads come from the same aggregates endpoint as the employee profile card
/// (`GET /partner/specialists/{id}/stats`); a specialist whose load fails stays
/// listed with an honest inline failure instead of hiding the rest of the team.
class TeamStatsScreen extends StatefulWidget {
  const TeamStatsScreen({super.key, required this.api});
  final OrdersApi api;

  @override
  State<TeamStatsScreen> createState() => _TeamStatsScreenState();
}

class _TeamStatsScreenState extends State<TeamStatsScreen> {
  List<({Specialist specialist, SpecialistStats? stats})>? _rows;
  bool _failed = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final team = await widget.api.specialists();
      final fetched = await Future.wait(team.map((person) async {
        try {
          return (specialist: person, stats: await widget.api.specialistStats(person.id));
        } catch (_) {
          return (specialist: person, stats: null);
        }
      }));
      fetched.sort((a, b) {
        final byCompleted = (b.stats?.completedOrders ?? -1).compareTo(a.stats?.completedOrders ?? -1);
        return byCompleted != 0 ? byCompleted : a.specialist.name.compareTo(b.specialist.name);
      });
      if (!mounted) return;
      setState(() {
        _rows = fetched;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['teamStatsTitle']),
        actions: [
          IconButton(
            key: const Key('refresh-team-stats'),
            tooltip: s['refresh'],
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_failed && _rows == null) {
      return ZErrorState(
        key: const Key('team-stats-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: _load,
      );
    }
    final rows = _rows;
    if (rows == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 96),
            ),
        ],
      );
    }
    if (rows.isEmpty) {
      return ZEmptyState(
        key: const Key('team-stats-empty'),
        title: s['teamEmptyTitle'],
        message: s['teamEmptyBody'],
      );
    }
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(ZSpace.md),
        itemCount: rows.length,
        separatorBuilder: (_, _) => const SizedBox(height: ZSpace.sm),
        itemBuilder: (context, i) {
          final row = rows[i];
          final stats = row.stats;
          Widget metric(String label, String value) => Padding(
                padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
                child: Row(
                  children: [
                    Expanded(child: Text(label)),
                    const SizedBox(width: ZSpace.sm),
                    Text(value, style: theme.textTheme.titleMedium),
                  ],
                ),
              );
          return ZCard(
            key: Key('team-stat-${row.specialist.id}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.specialist.name, style: theme.textTheme.titleMedium),
                const SizedBox(height: ZSpace.sm),
                if (stats == null)
                  Text(s['employeeStatsFailed'], style: theme.textTheme.bodyMedium?.copyWith(color: colors.danger))
                else ...[
                  metric(s['completedOrders'], '${stats.completedOrders}'),
                  metric(s['activeOrders'], '${stats.activeOrders}'),
                  metric(s['employeePublishedReviews'], '${stats.publishedReviews}'),
                  metric(
                    s['reviewsAverage'],
                    stats.ratingAvg == null
                        ? '—'
                        : stats.ratingAvg!.toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ','),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
