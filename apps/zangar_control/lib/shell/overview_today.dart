import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import '../events/events_api.dart';
import '../net/server_caps.dart';
import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import '../support/support_api.dart';
import '../support/support_sla_api.dart';
import '../ui/localization/today_loc.dart';
import '../ui/strings.dart';
import 'overview_data.dart';
import 'overview_stats.dart';
import 'overview_today_blocks.dart';
import 'overview_today_data.dart';
import 'overview_today_glyph.dart';

typedef _Read = AsyncSnapshot<Object?>;

/// The V3.1 Today blocks (Figma `CT-V3-02`, 127:245600 and 127:245682): figures, queues, what to start with, events.
///
/// Deviations: queues other than support have no server deadline; a figure that was not read is a dash, never a zero.
class TodayBoard extends StatelessWidget {
  const TodayBoard({
    super.key,
    required this.base,
    required this.today,
    required this.onDisputes,
    required this.onSupport,
    this.onOrders,
    this.onProblems,
    this.onCompanies,
    this.onSpecialists,
    this.onReviews,
    this.onEvents,
  });

  final OverviewData base;
  final TodayData today;
  final VoidCallback onDisputes;
  final VoidCallback onSupport;
  final VoidCallback? onOrders;

  /// The problem orders queue; without it the rows and the tile open the order list.
  final VoidCallback? onProblems;
  VoidCallback? get _problems => onProblems ?? onOrders;
  final VoidCallback? onCompanies;
  final VoidCallback? onSpecialists;
  final VoidCallback? onReviews;
  final VoidCallback? onEvents;

  Widget _with<T>(Future<T> future, Widget Function(AsyncSnapshot<T>) build) =>
      FutureBuilder<T>(future: future, builder: (context, snapshot) => build(snapshot));

  @override
  Widget build(BuildContext context) => _with(base.summary, (summary) {
    return _with(base.orders, (orders) {
      return _with(base.disputeList, (disputes) {
        return _with(base.supportList, (support) {
          return _with(today.today, (counts) {
            return _with(today.overdue, (overdue) {
              return _with(today.companies, (companies) {
                return _with(today.masters, (masters) {
                  return _with(today.moderation, (reviews) {
                    return _board(
                      context,
                      summary: summary.data,
                      orders: orders,
                      disputes: disputes,
                      support: support,
                      counts: counts.data,
                      overdue: overdue.data,
                      companies: companies,
                      masters: masters,
                      reviews: reviews,
                    );
                  });
                });
              });
            });
          });
        });
      });
    });
  });

  static bool _waiting(_Read read) => read.connectionState != ConnectionState.done;

  /// Age of an instant (UTC or offset) or of an Almaty wall-clock time, depending on how the client parsed it.
  static Duration _age(DateTime since) =>
      since.isUtc ? DateTime.now().difference(since) : almatyWallNow(DateTime.now()).difference(since);

  Widget _board(
    BuildContext context, {
    required DashboardSummary? summary,
    required AsyncSnapshot<List<ControlOrder>?> orders,
    required AsyncSnapshot<List<Dispute>?> disputes,
    required AsyncSnapshot<List<SupportRequest>?> support,
    required OrderSummaryCounts? counts,
    required OverdueSupport? overdue,
    required AsyncSnapshot<QueueFacts?> companies,
    required AsyncSnapshot<QueueFacts?> masters,
    required AsyncSnapshot<QueueFacts?> reviews,
  }) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final list = orders.data;
    final listCapped = list != null && list.length >= ServerCaps.orders;
    final now = summary?.asOf ?? almatyWallNow(DateTime.now());
    final problems = list == null ? null : (problemOrders(list, now)..sort((a, b) => a.slot.compareTo(b.slot)));
    final problemCount = summary != null
        ? '${summary.needsAttention}'
        : problems == null
        ? null
        : '${listCapped ? '≥' : ''}${problems.length}';
    final oldestProblem = listCapped || problems == null || problems.isEmpty ? null : problems.first;
    final open = list?.where((o) => o.isOpen).length;
    final openOrders = counts != null
        ? '${counts.created + counts.assigned + counts.inWork}'
        : open == null
        ? null
        : '${listCapped ? '≥' : ''}$open';

    QueueFacts? facts<T>(List<T>? rows, int cap, bool Function(T) isOpen, DateTime Function(T) at) =>
        rows == null ? null : QueueFacts.of([for (final r in rows.where(isOpen)) at(r)], cap, returned: rows.length);
    final disputeFacts = facts(disputes.data, ServerCaps.disputes, (d) => d.isOpen, (d) => d.createdAt);
    final supportFacts = facts(support.data, ServerCaps.support, (_) => true, (r) => r.createdAt);

    TodayQueue queue(String id, TodayGlyph glyph, String title, VoidCallback onTap, _Read read, QueueFacts? f,
            {int? late, bool deadline = false}) =>
        TodayQueue(
          rowKey: Key(id),
          glyph: glyph,
          title: todayText(s, title),
          shortTitle: title == 'reviews' ? todayText(s, 'reviewsShort') : null,
          onTap: onTap,
          open: f?.label,
          loading: _waiting(read),
          failed: !_waiting(read) && f == null,
          hasDeadline: deadline,
          overdue: late,
          oldest: f?.since == null ? null : todayAge(s, _age(f!.since!)),
        );

    final queues = [
      queue('overview-support', TodayGlyph.chat, 'support', onSupport, support, supportFacts,
          late: overdue?.overdue, deadline: true),
      if (onOrders != null)
        TodayQueue(
          rowKey: const Key('today-queue-problems'),
          glyph: TodayGlyph.alert,
          title: todayText(s, 'problemOrders'),
          onTap: _problems!,
          open: problemCount,
          loading: problemCount == null && _waiting(orders),
          failed: problemCount == null && !_waiting(orders),
          oldest: oldestProblem == null ? null : todayAge(s, now.difference(oldestProblem.slot)),
        ),
      queue('overview-disputes', TodayGlyph.shield, 'disputes', onDisputes, disputes, disputeFacts),
      if (today.applications != null && onCompanies != null && !(companies.data?.hidden ?? false))
        queue('today-queue-companies', TodayGlyph.building, 'companies', onCompanies!, companies, companies.data),
      if (today.specialists != null && onSpecialists != null && !(masters.data?.hidden ?? false))
        queue('today-queue-specialists', TodayGlyph.wrench, 'specialists', onSpecialists!, masters, masters.data),
      if (today.reviews != null && onReviews != null && !(reviews.data?.hidden ?? false))
        queue('today-queue-reviews', TodayGlyph.star, 'reviews', onReviews!, reviews, reviews.data),
    ];

    final late = overdue == null ? null : '${overdue.overdue}';
    TodayKpi problemTile(String note) => TodayKpi(
      id: 'problems',
      label: todayText(s, 'problems'),
      note: todayText(s, note),
      value: problemCount,
      color: z.warningFg,
      onTap: _problems,
    );
    TodayKpi overdueTile(String label, String note) => TodayKpi(
      id: 'overdue',
      label: todayText(s, label),
      note: todayText(s, note),
      value: late,
      color: z.dangerFg,
      onTap: onSupport,
    );
    TodayKpi orderTile(String id, String label, String note, String? value, [Color? color]) => TodayKpi(
      id: id,
      label: todayText(s, label),
      note: todayText(s, note),
      value: value,
      color: color,
      onTap: onOrders,
    );

    return LayoutBuilder(
      builder: (context, bounds) {
        final wide = bounds.maxWidth >= 600;
        final gap = wide ? 16.0 : 8.0;
        final tiles = wide
            ? [
                orderTile('in-work', 'inWork', 'now', openOrders),
                orderTile('done', 'doneToday', 'byOrders', counts?.completedToday.toString(), z.successFg),
                orderTile('cancelled', 'cancelledToday', 'byOrders', counts?.cancelledToday.toString()),
                problemTile('needDecision'),
                overdueTile('overdueMany', 'supportTickets'),
              ]
            : [overdueTile('overdue', 'supportShort'), problemTile('ordersShort')];
        Widget heading(String key) =>
            Text(todayText(s, key), style: ZV31Text.subtitle.copyWith(color: z.ink));
        final start = wide ? _start(s, z, overdue, oldestProblem, now) : const <Widget>[];
        final main = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (wide) heading('queues'),
            TodayQueues(queues: queues),
            if (start.isNotEmpty) ...[
              heading('start'),
              TodayCard(padding: const EdgeInsets.symmetric(horizontal: 16), child: Column(children: start)),
            ],
          ],
        );
        final events = wide && today.events != null ? _events(s, z, list) : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: wide ? 16 : 12,
          children: [
            TodayKpiRow(tiles: tiles, gap: gap),
            if (events == null)
              main
            else if (bounds.maxWidth >= 960)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 16,
                children: [
                  Expanded(child: main),
                  SizedBox(width: 360, child: events),
                ],
              )
            else ...[main, events],
          ],
        );
      },
    );
  }

  List<Widget> _start(Strings s, ZV31 z, OverdueSupport? overdue, ControlOrder? problem, DateTime now) {
    Widget right(String text) =>
        Text(text, textAlign: TextAlign.end, style: ZV31Text.bodyStrong.copyWith(color: z.ink));
    String two(int v) => v.toString().padLeft(2, '0');
    String priority(SupportQueueItem i) => todayText(s, switch (i.priority) {
      'high' => 'priorityHigh',
      'low' => 'priorityLow',
      _ => 'priorityMedium',
    });
    final rows = <Widget>[
      for (final i in overdue?.first ?? const <SupportQueueItem>[])
        TodayRow(
          key: Key('today-start-${i.id}'),
          glyph: TodayGlyph.chat,
          title: i.message,
          subtitle: [
            todayText(s, 'support'),
            priority(i),
            if (i.orderNumber != null) '№${i.orderNumber}',
          ].join(' · '),
          trailing: right('${todayText(s, 'overdueBy')} ${todayAge(s, DateTime.now().difference(i.dueAt))}'),
          onTap: onSupport,
        ),
      if (problem != null && onOrders != null)
        TodayRow(
          key: Key('today-start-${problem.id}'),
          glyph: TodayGlyph.alert,
          title: '${problem.serviceTitle} · ${todayText(s, 'visit')} '
              '${two(problem.slot.day)}.${two(problem.slot.month)} ${two(problem.slot.hour)}:${two(problem.slot.minute)}',
          subtitle: [
            '${todayText(s, 'problemOrder')}${problem.orderNumber.isEmpty ? '' : ' №${problem.orderNumber}'}',
            problem.partnerName,
          ].join(' · '),
          trailing: right(todayAge(s, now.difference(problem.slot))),
          onTap: _problems,
        ),
    ];
    return rows;
  }

  Widget _events(Strings s, ZV31 z, List<ControlOrder>? orders) {
    final numbers = {for (final o in orders ?? const <ControlOrder>[]) o.id: o.orderNumber};
    String two(int v) => v.toString().padLeft(2, '0');
    String when(DateTime at) {
      final now = almatyWallNow(DateTime.now());
      final days = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
      final time = '${two(at.hour)}:${two(at.minute)}';
      return switch (days) {
        0 => time,
        1 => '${todayText(s, 'yesterday')}, $time',
        _ => '${two(at.day)}.${two(at.month)}, $time',
      };
    }

    String title(PlatformEvent e) {
      final known = s['ev.${e.code}'];
      final name = known == 'ev.${e.code}' ? s['ev.other'] : known;
      final number = numbers[e.refId];
      return number == null || number.isEmpty ? name : '$name, №$number';
    }

    return TodayCard(
      key: const Key('today-events'),
      padding: const EdgeInsets.all(16),
      child: _with(today.feed, (feed) {
        final rows = feed.data;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            Text(todayText(s, 'events'), style: ZV31Text.subtitle.copyWith(color: z.ink)),
            if (_waiting(feed))
              const ZSkeleton(height: 96)
            else if (rows == null || rows.isEmpty)
              Text(
                rows == null ? s['overviewUnavailable'] : todayText(s, 'noEvents'),
                style: ZV31Text.caption.copyWith(color: z.inkMuted),
              )
            else
              for (final e in rows) TodayRow(title: title(e), subtitle: when(e.at)),
            if (onEvents != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(key: const Key('open-events'), onPressed: onEvents, child: Text(todayText(s, 'allEvents'))),
              ),
          ],
        );
      }),
    );
  }
}
