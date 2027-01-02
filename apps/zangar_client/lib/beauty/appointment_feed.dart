import 'package:zangar_beauty_api/zangar_beauty_api.dart';

/// The Beauty change feed of the signed-in client (`/consumer/realtime/events`). Beauty has no socket, so an open visit
/// asks it. A signal carries identifiers only: the visit is then read again over REST.
class AppointmentFeed {
  AppointmentFeed(this.api);
  final ClientBeautyApi api;
  String? _cursor;
  final _seen = <int>{};

  /// Whether visit [id] changed since the previous call. The first call only takes the cursor. The server repeats
  /// recent events until they settle, so each one counts once. An unreadable feed means "nothing new".
  Future<bool> changed(String id) async {
    try {
      final page = await api.transport.object('GET', '/consumer/realtime/events', query: {'cursor': ?_cursor});
      final first = _cursor == null;
      _cursor = page['cursor'] as String?;
      var found = page['reset'] == true;
      for (final e in (page['events'] as List<dynamic>).cast<Map<String, dynamic>>()) {
        if (e['appointmentId'] == id && _seen.add((e['id'] as num).toInt())) found = true;
      }
      return found && !first;
    } on BeautyException {
      return false;
    }
  }
}
