import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';

typedef PlatformEvent = ({
  String id,
  String kind,
  String code,
  String severity,
  String refId,
  DateTime at,
});

typedef EventCounts = ({int critical, int warning, int confirmation, int info});

typedef EventPage = ({
  int total,
  EventCounts counts,
  List<PlatformEvent> items,
});

abstract interface class EventsApi {
  /// [severity] is '' for every severity.
  Future<EventPage> platformEvents({
    required int days,
    String severity = '',
    int limit = 50,
    int offset = 0,
  });
}

EventPage parseEventPage(Map<String, dynamic> data) {
  final c = data['counts'] as Map<String, dynamic>;
  return (
    total: data['total'] as int,
    counts: (
      critical: c['critical'] as int,
      warning: c['warning'] as int,
      confirmation: c['confirmation'] as int,
      info: c['info'] as int,
    ),
    items: [
      for (final row in (data['items'] as List).cast<Map<String, dynamic>>())
        (
          id: row['id'] as String,
          kind: row['kind'] as String,
          code: row['code'] as String,
          severity: row['severity'] as String,
          refId: row['refId'] as String,
          at: HttpDisputesApi.wall(row['at'] as String),
        ),
    ],
  );
}

/// Mixed into the Control orders client, which already owns the base URL and the authorised sender.
mixin EventsFetch implements EventsApi {
  String get baseUrl;
  AuthorizedSend get send;
  Duration get timeout;

  @override
  Future<EventPage> platformEvents({
    required int days,
    String severity = '',
    int limit = 50,
    int offset = 0,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/control/events').replace(
      queryParameters: {
        'days': '$days',
        if (severity.isNotEmpty) 'severity': severity,
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    final body = await controlJson(
      send,
      timeout,
      () => http.Request('GET', uri)..headers['Accept'] = 'application/json',
    );
    return parseEventPage(body! as Map<String, dynamic>);
  }
}
