import 'package:flutter/foundation.dart' show SynchronousFuture;

import '../applications/applications_api.dart';
import '../disputes/models.dart' show ControlApiException;
import '../events/events_api.dart';
import '../net/server_caps.dart';
import '../orders/orders_page_api.dart';
import '../reviews/reviews_api.dart';
import '../specialists/specialist_requests_api.dart';
import '../support/support_api.dart';
import '../support/support_sla_api.dart';

/// One queue of the Today screen. [count] counts what the server returned; [capped] makes it a lower bound, and
/// [since] (the oldest waiting record) is then unknown. [hidden] means the operator may not read this queue.
class QueueFacts {
  const QueueFacts({this.count = 0, this.capped = false, this.since, this.hidden = false});

  factory QueueFacts.of(Iterable<DateTime?> waiting, int cap, {int? returned}) {
    final all = waiting.toList();
    final capped = (returned ?? all.length) >= cap;
    final dates = all.whereType<DateTime>().toList()..sort();
    return QueueFacts(count: all.length, capped: capped, since: capped || dates.isEmpty ? null : dates.first);
  }

  final int count;
  final bool capped;
  final DateTime? since;
  final bool hidden;

  String get label => capped ? '≥$count' : '$count';
}

/// Overdue support requests: how many, and the first ones to start from.
typedef OverdueSupport = ({int overdue, List<SupportQueueItem> first});

/// The reads of the V3.1 Today screen that the older dashboard did not make. A null value is a failed or absent read.
class TodayData {
  TodayData({this.ordersPage, this.applications, this.specialists, this.reviews, this.events, SupportApi? support}) {
    final sla = support == null ? null : supportSlaOf(support);
    today = _read(ordersPage == null ? null : () async => (await ordersPage!.page(size: 1)).summary);
    overdue = _read(sla == null ? null : () async {
      final stats = await sla.sla();
      final first = stats.overdue == 0 ? <SupportQueueItem>[] : (await sla.queue(overdue: true, limit: 2)).items;
      return (overdue: stats.overdue, first: first);
    });
    companies = _queue(applications == null ? null : _companies);
    masters = _queue(specialists == null ? null : _masters);
    moderation = _queue(reviews == null ? null : _reviews);
    feed = _read(events == null ? null : () async => (await events!.platformEvents(days: 7, limit: 7)).items);
  }

  TodayData._(this.ordersPage, this.applications, this.specialists, this.reviews, this.events);

  final OrdersPageApi? ordersPage;
  final ApplicationsApi? applications;
  final SpecialistRequestsApi? specialists;
  final ReviewsApi? reviews;
  final EventsApi? events;

  late final Future<OrderSummaryCounts?> today;
  late final Future<OverdueSupport?> overdue;
  late final Future<QueueFacts?> companies;
  late final Future<QueueFacts?> masters;
  late final Future<QueueFacts?> moderation;
  late final Future<List<PlatformEvent>?> feed;

  /// Already completed reads for a background refresh; a failed one keeps the value of [previous].
  Future<TodayData> settledOver(TodayData previous) async {
    final next = TodayData._(ordersPage, applications, specialists, reviews, events);
    next.today = SynchronousFuture(await today ?? await previous.today);
    next.overdue = SynchronousFuture(await overdue ?? await previous.overdue);
    next.companies = SynchronousFuture(await companies ?? await previous.companies);
    next.masters = SynchronousFuture(await masters ?? await previous.masters);
    next.moderation = SynchronousFuture(await moderation ?? await previous.moderation);
    next.feed = SynchronousFuture(await feed ?? await previous.feed);
    return next;
  }

  static Future<T?> _read<T>(Future<T?> Function()? read) async {
    if (read == null) return null;
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }

  static Future<QueueFacts?> _queue(Future<QueueFacts> Function()? read) async {
    if (read == null) return null;
    try {
      return await read();
    } on ControlApiException catch (e) {
      return e.forbidden ? const QueueFacts(hidden: true) : null;
    } catch (_) {
      return null;
    }
  }

  static DateTime? _time(Object? value) => value is String ? DateTime.tryParse(value) : null;

  /// The server lists waiting applications first, so a full page of them may not be all of them.
  Future<QueueFacts> _companies() async {
    const size = 100;
    final all = await applications!.list(size: size);
    return QueueFacts.of([
      for (final a in all)
        if (a['status'] == 'SUBMITTED' || a['status'] == 'UNDER_REVIEW') _time(a['submittedAt']),
    ], size);
  }

  /// New and in-review requests. Pages are newest first, so the last row of each is its oldest.
  Future<QueueFacts> _masters() async {
    var count = 0;
    DateTime? since;
    for (final status in [RequestStatus.newRequest, RequestStatus.inReview]) {
      var page = await specialists!.requests(status: status, limit: 1);
      count += page.total;
      if (page.total > 1) page = await specialists!.requests(status: status, limit: 1, offset: page.total - 1);
      final at = page.total == 0 || page.items.isEmpty ? null : page.items.first.createdAt;
      if (at != null && (since == null || at.isBefore(since))) since = at;
    }
    return QueueFacts(count: count, since: since);
  }

  Future<QueueFacts> _reviews() async {
    final unpublished = await reviews!.list(published: false);
    return QueueFacts.of([for (final r in unpublished) _time(r.createdAt)], ServerCaps.reviews);
  }
}
