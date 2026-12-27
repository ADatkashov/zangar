import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import 'support_api.dart';
import '../net/control_timeouts.dart';

/// One row of the Control support queue with its SLA state (slots 074, 075).
class SupportQueueItem {
  const SupportQueueItem({
    required this.id,
    required this.category,
    required this.priority,
    required this.status,
    required this.message,
    required this.createdAt,
    required this.dueAt,
    required this.overdue,
    this.orderNumber,
    this.assigneeSubject,
    this.assigneeName,
    this.minutesLeft,
  });

  factory SupportQueueItem.fromJson(Map<String, dynamic> j) => SupportQueueItem(
    id: j['id'] as String,
    category: j['category'] as String,
    priority: j['priority'] as String,
    status: j['status'] as String,
    message: j['message'] as String,
    orderNumber: j['orderNumber'] as String?,
    assigneeSubject: j['assigneeSubject'] as String?,
    assigneeName: j['assigneeName'] as String?,
    createdAt: DateTime.parse(j['createdAt'] as String),
    dueAt: DateTime.parse(j['dueAt'] as String),
    overdue: j['overdue'] as bool,
    minutesLeft: (j['minutesLeft'] as num?)?.toInt(),
  );

  final String id;
  final String category;

  /// high | medium | low
  final String priority;

  /// open | answered
  final String status;
  final String message;
  final String? orderNumber;
  final String? assigneeSubject;
  final String? assigneeName;
  final DateTime createdAt;
  final DateTime dueAt;
  final bool overdue;

  /// Open requests only; negative when overdue.
  final int? minutesLeft;
}

typedef SupportQueuePage = ({
  int total,
  ({int open, int answered, int overdue, int unassigned, int mine}) counts,
  List<SupportQueueItem> items,
});

typedef SupportSla = ({
  int total,
  int open,
  int answered,
  int overdue,
  int unassignedOpen,
  int? averageFirstResponseMinutes,
  int? withinSlaPercent,
  List<({String priority, int slaMinutes, int open, int overdue})> byPriority,
});

abstract interface class SupportSlaApi {
  Future<SupportQueuePage> queue({
    String? status,
    String? priority,
    String? assignee,
    bool? overdue,
    String query = '',
    int limit = 20,
    int offset = 0,
  });

  Future<SupportSla> sla({int days = 30});

  /// A null subject unassigns. 422 `invalid_assignee` when it is neither the caller nor an active operator.
  Future<SupportQueueItem> assign(String id, String? assigneeSubject);

  Future<SupportQueueItem> setPriority(String id, String priority);
}

class HttpSupportSlaApi implements SupportSlaApi {
  HttpSupportSlaApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.standard,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Map<String, dynamic>> _call(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) async {
    final out = await controlJson(send, timeout, () {
      final r =
          http.Request(
              method,
              Uri.parse('$baseUrl$path').replace(queryParameters: query),
            )
            ..headers['Accept'] = 'application/json';
      if (body != null) {
        r.headers['Content-Type'] = 'application/json';
        r.body = jsonEncode(body);
      }
      return r;
    });
    return out! as Map<String, dynamic>;
  }

  @override
  Future<SupportQueuePage> queue({
    String? status,
    String? priority,
    String? assignee,
    bool? overdue,
    String query = '',
    int limit = 20,
    int offset = 0,
  }) async {
    final j = await _call(
      'GET',
      '/api/v1/control/support/queue',
      query: {
        'status': ?status,
        'priority': ?priority,
        'assignee': ?assignee,
        if (overdue != null) 'overdue': '$overdue',
        if (query.trim().isNotEmpty) 'q': query.trim(),
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    final c = j['counts'] as Map<String, dynamic>;
    return (
      total: j['total'] as int,
      counts: (
        open: c['open'] as int,
        answered: c['answered'] as int,
        overdue: c['overdue'] as int,
        unassigned: c['unassigned'] as int,
        mine: c['mine'] as int,
      ),
      items: [
        for (final r in (j['items'] as List<dynamic>).cast<Map<String, dynamic>>())
          SupportQueueItem.fromJson(r),
      ],
    );
  }

  @override
  Future<SupportSla> sla({int days = 30}) async {
    final j = await _call(
      'GET',
      '/api/v1/control/support/sla',
      query: {'days': '$days'},
    );
    return (
      total: j['total'] as int,
      open: j['open'] as int,
      answered: j['answered'] as int,
      overdue: j['overdue'] as int,
      unassignedOpen: j['unassignedOpen'] as int,
      averageFirstResponseMinutes: (j['averageFirstResponseMinutes'] as num?)
          ?.toInt(),
      withinSlaPercent: (j['withinSlaPercent'] as num?)?.toInt(),
      byPriority: [
        for (final p
            in (j['byPriority'] as List<dynamic>).cast<Map<String, dynamic>>())
          (
            priority: p['priority'] as String,
            slaMinutes: p['slaMinutes'] as int,
            open: p['open'] as int,
            overdue: p['overdue'] as int,
          ),
      ],
    );
  }

  @override
  Future<SupportQueueItem> assign(String id, String? assigneeSubject) async =>
      SupportQueueItem.fromJson(
        await _call(
          'PUT',
          '/api/v1/control/support-requests/$id/assignment',
          body: {'assigneeSubject': assigneeSubject},
        ),
      );

  @override
  Future<SupportQueueItem> setPriority(String id, String priority) async =>
      SupportQueueItem.fromJson(
        await _call(
          'PUT',
          '/api/v1/control/support-requests/$id/priority',
          body: {'priority': priority},
        ),
      );
}

/// The SLA client for a [SupportApi]: the HTTP implementation shares its base URL and authorised sender, tests and
/// other fakes implement [SupportSlaProvider]. Null means the build has no SLA backend (the screens then say so).
abstract interface class SupportSlaProvider {
  SupportSlaApi? get sla;
}

SupportSlaApi? supportSlaOf(SupportApi api) {
  if (api is SupportSlaProvider) return (api as SupportSlaProvider).sla;
  if (api is HttpSupportApi) return HttpSupportSlaApi(baseUrl: api.baseUrl, send: api.send);
  return null;
}
