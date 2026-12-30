import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';

/// One item of the operator's own feed (`GET /control/notifications`): opened disputes and reported problems.
typedef ControlNotice = ({int id, String bookingId, String? orderNumber, String serviceTitle, String action, DateTime at, bool read});

typedef ControlNoticeFeed = ({int unread, List<ControlNotice> items});

abstract interface class ControlNotificationsApi {
  Future<ControlNoticeFeed> notifications();
  Future<void> markAllRead();
}

ControlNoticeFeed parseNoticeFeed(Map<String, dynamic> j) => (
  unread: (j['unread'] as num).toInt(),
  items: [
    for (final r in (j['items'] as List<dynamic>).cast<Map<String, dynamic>>())
      (
        id: (r['id'] as num).toInt(),
        bookingId: r['bookingId'] as String,
        orderNumber: r['orderNumber'] as String?,
        serviceTitle: r['serviceTitle'] as String,
        action: r['action'] as String,
        at: HttpDisputesApi.wall(r['at'] as String),
        read: r['read'] as bool,
      ),
  ],
);

/// Mixed into the Control orders client, which already owns the base URL and the authorised sender.
mixin NotificationsFetch implements ControlNotificationsApi {
  String get baseUrl;
  AuthorizedSend get send;
  Duration get timeout;

  @override
  Future<ControlNoticeFeed> notifications() async => parseNoticeFeed(
    (await controlJson(
          send,
          timeout,
          () => http.Request('GET', Uri.parse('$baseUrl/api/v1/control/notifications'))..headers['Accept'] = 'application/json',
        ))!
        as Map<String, dynamic>,
  );

  @override
  Future<void> markAllRead() async {
    await controlJson(send, timeout, () => http.Request('POST', Uri.parse('$baseUrl/api/v1/control/notifications/read')));
  }
}
