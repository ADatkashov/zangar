import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_design/zangar_design.dart';

import '../disputes/disputes_api.dart';
import '../orders/orders_api.dart';
import 'order_chat_api.dart';
import '../net/control_timeouts.dart';

/// Operator actions on an order (slots 044, 045, 046; ADR-018) over `/api/v1/control/booking-requests/{id}`.
/// Every mutation needs an explicit reason and a client-generated idempotency key (reuse the same key when retrying the
/// same submit; a new key for a new decision).
typedef OrderActionResult = ({
  String orderId,
  String action,
  String status,
  String? slotStart,
  bool replayed,
});

typedef CommunicationItem = ({
  String kind,
  DateTime at,
  String actorRole,
  String action,
  String? text,
});

typedef CommunicationFeed = ({List<CommunicationItem> items, bool truncated});

const orderCancelCategories = [
  'changed_plans',
  'wrong_time_or_address',
  'price',
  'specialist_request',
  'no_longer_needed',
  'other',
];

abstract class OrderActionsApi {
  Future<OrderActionResult> cancel(
    String orderId, {
    required String idempotencyKey,
    required String category,
    required String reason,
  });

  Future<OrderActionResult> reschedule(
    String orderId, {
    required String idempotencyKey,
    required DateTime slot,
    required String reason,
  });

  Future<CommunicationFeed> communications(String orderId);

  Future<CommunicationItem> addNote(String orderId, String body);
}

OrderActionResult parseOrderAction(Map<String, dynamic> j) => (
  orderId: j['orderId'] as String,
  action: j['action'] as String,
  status: j['status'] as String,
  slotStart: j['slotStart'] as String?,
  replayed: j['replayed'] as bool? ?? false,
);

CommunicationItem parseCommunicationItem(Map<String, dynamic> j) => (
  kind: j['kind'] as String,
  at: DateTime.parse(j['at'] as String),
  actorRole: j['actorRole'] as String? ?? '',
  action: j['action'] as String? ?? '',
  text: j['text'] as String?,
);

CommunicationFeed parseCommunicationFeed(Map<String, dynamic> j) => (
  items: [
    for (final i in j['items'] as List<dynamic>)
      parseCommunicationItem(i as Map<String, dynamic>),
  ],
  truncated: j['truncated'] as bool? ?? false,
);

class HttpOrderActionsApi implements OrderActionsApi, OrderChatReviewApi {
  HttpOrderActionsApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.coldStart,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Map<String, dynamic>> _call(
    String method,
    String orderId,
    String path, {
    String? idempotencyKey,
    Map<String, Object?>? body,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/api/v1/control/booking-requests/${Uri.encodeComponent(orderId)}$path',
    );
    final json = await controlJson(send, timeout, () {
      final r = http.Request(method, uri)
        ..headers['Accept'] = 'application/json';
      if (idempotencyKey != null) r.headers['Idempotency-Key'] = idempotencyKey;
      if (body != null) {
        r.headers['Content-Type'] = 'application/json';
        r.body = jsonEncode(body);
      }
      return r;
    });
    return json! as Map<String, dynamic>;
  }

  @override
  Future<OrderActionResult> cancel(
    String orderId, {
    required String idempotencyKey,
    required String category,
    required String reason,
  }) async => parseOrderAction(
    await _call(
      'POST',
      orderId,
      '/cancel',
      idempotencyKey: idempotencyKey,
      body: {'category': category, 'reason': reason.trim()},
    ),
  );

  @override
  Future<OrderActionResult> reschedule(
    String orderId, {
    required String idempotencyKey,
    required DateTime slot,
    required String reason,
  }) async => parseOrderAction(
    await _call(
      'POST',
      orderId,
      '/reschedule',
      idempotencyKey: idempotencyKey,
      body: {'slot': CityTime.toWire(slot), 'reason': reason.trim()},
    ),
  );

  @override
  Future<OrderChatPage> chat(String orderId, {int? before}) async {
    final uri = Uri.parse(
      '$baseUrl/api/v1/control/orders/${Uri.encodeComponent(orderId)}/chat',
    ).replace(queryParameters: before == null ? null : {'before': '$before'});
    final json = await controlJson(
      send,
      timeout,
      () => http.Request('GET', uri)..headers['Accept'] = 'application/json',
    );
    return parseOrderChat(json! as Map<String, dynamic>);
  }

  @override
  Future<CommunicationFeed> communications(String orderId) async =>
      parseCommunicationFeed(await _call('GET', orderId, '/communications'));

  @override
  Future<CommunicationItem> addNote(String orderId, String body) async =>
      parseCommunicationItem(
        await _call('POST', orderId, '/notes', body: {'body': body.trim()}),
      );
}

/// Implemented by fakes that carry their own [OrderActionsApi].
abstract interface class OrderActionsProvider {
  OrderActionsApi? get actions;
}

/// The operator-actions client for a [ControlOrdersApi]: the HTTP orders client shares its base URL and sender.
OrderActionsApi? orderActionsOf(ControlOrdersApi api) {
  if (api is OrderActionsProvider) return (api as OrderActionsProvider).actions;
  if (api is HttpControlOrdersApi) {
    return HttpOrderActionsApi(baseUrl: api.baseUrl, send: api.send);
  }
  return null;
}
