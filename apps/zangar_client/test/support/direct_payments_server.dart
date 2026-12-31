import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_client/booking/http_backend.dart';

/// Test-only Home Services double of the client endpoints of docs/payments/DIRECT_PAYMENT.md, spoken to through
/// the real [HttpBackend], so every widget test also checks paths, bodies, headers and parsing.
class DirectPaymentsServer {
  String mode = 'direct';
  bool savedMethods = false;
  bool configDown = false;
  int amount = 15000;

  /// Promo codes on offer; `SALE10` takes 10% off.
  bool promoCodes = false;
  String? promo;
  int get discount => promo == null ? 0 : amount ~/ 10;
  String? blockedReason;
  String partner = 'ТОО «Мастер Сервис»';
  List<Map<String, Object?>> methods = [
    {'kind': 'kaspi_qr', 'instructions': 'QR выдаст мастер. Подробнее: https://example.test/pay'},
    {'kind': 'cash', 'instructions': null},
  ];
  Map<String, Object?>? payment;
  List<Map<String, Object?>> history = [];
  List<Map<String, Object?>> returns = [];
  final calls = <String>[];
  final bodies = <Object?>[];
  final idempotencyKeys = <String>[];

  /// Fails the next POST with this status and code.
  (int, String)? failNext;

  late final backend = HttpBackend(baseUrl: 'https://api.test', send: (build) async => _serve(build() as http.Request));

  Map<String, Object?> intent(String status, {String method = 'cash', String mode = 'direct', Map<String, Object?> extra = const {}}) => {
        'id': 'i1',
        'orderId': 'o1',
        'orderNumber': 'Z-100043',
        'status': status,
        'amountTenge': amount,
        'commissionTenge': 0,
        'refundedTenge': 0,
        'provider': mode == 'direct' ? 'direct' : 'mock',
        'currency': 'KZT',
        'createdAt': '2026-12-12T10:00:00+05:00',
        'mode': mode,
        'method': method,
        'instructions': null,
        'claimedAt': status == 'processing' ? '2026-12-12T10:05:00+05:00' : null,
        'confirmedAt': status == 'succeeded' ? '2026-12-12T11:00:00+05:00' : null,
        'confirmedByRole': status == 'succeeded' ? 'business' : null,
        'rejectedAt': null,
        'rejectionReason': null,
        'partnerName': partner,
        'openReturns': 0,
        ...extra,
      };

  Map<String, Object?> returnOf(String state) => {
        'id': 'r1',
        'intentId': 'i1',
        'orderId': 'o1',
        'orderNumber': 'Z-100043',
        'amountTenge': 5000,
        'reason': 'Частичный возврат по договорённости',
        'state': state,
        'method': 'cash',
        'requestedByRole': 'business',
        'createdAt': '2026-12-13T10:00:00+05:00',
        'sentAt': '2026-12-13T10:00:00+05:00',
        'closedAt': null,
        'closedByRole': null,
        'closeNote': null,
        'disputeId': null,
      };

  Object _detail() => {'payment': payment, 'history': history, 'returns': returns};

  http.Response _ok(Object? body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

  http.Response _problem(int status, String code) => _ok({'code': code}, status);

  http.Response _serve(http.Request r) {
    final path = r.url.path.replaceFirst('/api/v1', '');
    final call = '${r.method} $path';
    calls.add(call);
    bodies.add(r.body.isEmpty ? null : jsonDecode(r.body));
    final fail = failNext;
    if (r.method == 'POST' && fail != null) {
      failNext = null;
      return _problem(fail.$1, fail.$2);
    }
    final body = r.body.isEmpty ? const <String, dynamic>{} : jsonDecode(r.body) as Map<String, dynamic>;
    switch (call) {
      case 'GET /me/payment-config':
        return configDown ? _problem(503, 'unavailable') : _ok({'mode': mode, 'savedMethodsSupported': savedMethods});
      case 'GET /me/orders/o1/payment-options':
        return _ok({
          'mode': mode,
          'orderId': 'o1',
          'amountTenge': amount - discount,
          'grossTenge': amount,
          'discountTenge': discount,
          'promoCode': promo,
          'promoCodes': promoCodes,
          'currency': 'KZT',
          'payable': blockedReason == null,
          'blockedReason': blockedReason,
          'partnerName': partner,
          'methods': methods,
        });
      case 'POST /me/marketing/orders/o1/promo':
        if (body['code'] != 'SALE10') return _problem(422, 'promo_not_found');
        promo = 'SALE10';
        return _ok({'discountTenge': discount});
      case 'DELETE /me/marketing/orders/o1/promo':
        promo = null;
        return http.Response('', 204);
      case 'GET /me/orders/o1/payment':
        return payment == null ? _problem(404, 'payment_not_found') : _ok(payment);
      case 'POST /me/orders/o1/payment-intents':
        idempotencyKeys.add(r.headers['Idempotency-Key']!);
        final existed = payment != null && payment!['status'] == 'created';
        payment = intent('created', method: body['method'] as String, extra: {
          'instructions': methods.firstWhere((m) => m['kind'] == body['method'])['instructions'],
          if (existed) 'rejectionReason': payment!['rejectionReason'],
        });
        return _ok(payment, existed ? 200 : 201);
      case 'POST /me/payments/i1/claim':
        payment = {...payment!, 'status': 'processing', 'claimedAt': '2026-12-12T10:05:00+05:00', 'rejectionReason': null};
        return _ok(payment);
      case 'POST /me/payments/i1/cancel':
        payment = {...payment!, 'status': 'cancelled'};
        return _ok(payment);
      case 'GET /me/payment-methods':
        return _ok(const <Object>[]);
      case 'GET /me/payments':
        return _ok([?payment]);
      case 'GET /me/payments/i1':
        return _ok(_detail());
      case 'POST /me/payments/i1/returns/r1/confirm':
        returns = [returnOf('confirmed')];
        payment = {...payment!, 'status': 'partially_refunded', 'refundedTenge': 5000, 'openReturns': 0};
        return _ok(_detail());
      case 'POST /me/payments/i1/returns/r1/reject':
        returns = [returnOf('rejected')];
        payment = {...payment!, 'openReturns': 0};
        return _ok(_detail());
      default:
        return _problem(404, 'not_found');
    }
  }
}
