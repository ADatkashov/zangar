import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_business/payments/payments_api.dart';

/// Stand-in for the partner payment endpoints of docs/payments/DIRECT_PAYMENT.md: records every request
/// and answers with the JSON shapes of the contract.
class PaymentsServer {
  PaymentsServer({this.status = 'processing', this.canConfirm = true, this.amount = 15000, this.mode = 'direct'});

  String? status;
  bool canConfirm;
  bool canEdit = true;
  bool forbidden = false;
  int amount;

  /// A company-funded promo discount already taken off [amount].
  int discount = 0;

  /// The order-level amount when it differs from the payment's (an earlier attempt).
  int? orderAmount;
  String mode;
  String? rejectionReason;

  /// Set to make the next write fail once with this problem code.
  String? failNext;
  int failStatus = 409;
  List<Map<String, Object?>> returns = [];
  final Set<String> enabled = {'kaspi_qr', 'cash'};
  final Map<String, String> instructions = {'kaspi_qr': 'QR у мастера'};
  bool collector = false;
  final requests = <http.Request>[];

  late final PaymentsApi api = HttpPaymentsApi(baseUrl: 'https://api.test', send: (build) async => _handle(build() as http.Request));

  List<String> get writes => [for (final r in requests) if (r.method != 'GET') '${r.method} ${r.url.path}'];
  Map<String, dynamic> body(int i) => jsonDecode([for (final r in requests) if (r.method != 'GET') r][i].body) as Map<String, dynamic>;

  Map<String, Object?> payment() => {
    'id': 'p1',
    'orderId': 'o1',
    'orderNumber': 'HS-100',
    'status': status,
    'amountTenge': amount,
    'commissionTenge': 0,
    'refundedTenge': 0,
    'provider': 'direct',
    'currency': 'KZT',
    'createdAt': '2026-12-20T09:00:00Z',
    'mode': mode,
    'method': 'kaspi_qr',
    'instructions': 'QR у мастера',
    'claimedAt': '2026-12-20T10:00:00Z',
    'confirmedAt': status == 'succeeded' ? '2026-12-20T11:00:00Z' : null,
    'confirmedByRole': status == 'succeeded' ? 'business' : null,
    'rejectedAt': rejectionReason == null ? null : '2026-12-20T11:00:00Z',
    'rejectionReason': rejectionReason,
    'partnerName': 'Company',
    'openReturns': returns.length,
  };

  Map<String, Object?> orderPayment() => {
    'mode': mode,
    'orderId': 'o1',
    'amountTenge': orderAmount ?? amount,
    'grossTenge': (orderAmount ?? amount) + discount,
    'discountTenge': discount,
    'promoCode': discount > 0 ? 'SALE10' : null,
    'payable': true,
    'canConfirm': canConfirm,
    'methods': enabled.toList(),
    'payment': status == null ? null : payment(),
    'returns': returns,
    'history': [
      {'type': 'payment.claimed', 'at': '2026-12-20T10:00:00Z', 'actorRole': 'consumer', 'amountTenge': amount, 'reason': null},
    ],
  };

  Map<String, Object?> settings() => {
    'mode': mode,
    'commissionBps': 0,
    'canEdit': canEdit,
    'methods': [
      for (final k in ['kaspi_qr', 'remote', 'cash', 'card_pos', 'other']) {'kind': k, 'enabled': enabled.contains(k), 'instructions': instructions[k]},
    ],
    'collectors': [
      {'specialistId': 'sp1', 'name': 'Ерлан', 'linked': true, 'canConfirm': collector},
    ],
  };

  static Map<String, Object?> returnJson(String state, {String id = 'r1', int amount = 5000}) => {
    'id': id,
    'intentId': 'p1',
    'orderId': 'o1',
    'orderNumber': 'HS-100',
    'amountTenge': amount,
    'reason': 'Скидка',
    'state': state,
    'method': null,
    'requestedByRole': 'control',
    'createdAt': '2026-12-21T09:00:00Z',
    'sentAt': null,
    'closedAt': null,
    'closedByRole': null,
    'closeNote': null,
    'disputeId': null,
  };

  http.Response _json(Object? value, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(value)), code);

  Future<http.Response> _handle(http.Request r) async {
    requests.add(r);
    final path = r.url.path.replaceFirst('/api/v1/partner', '');
    if (r.method != 'GET' && failNext != null) {
      final code = failNext!;
      failNext = null;
      return _json({'code': code}, failStatus);
    }
    if (forbidden) return _json({'code': 'insufficient_role'}, 403);
    final b = r.body.isEmpty ? const <String, dynamic>{} : jsonDecode(r.body) as Map<String, dynamic>;
    switch ((r.method, path)) {
      case ('GET', '/orders/o1/payment'):
        return _json(orderPayment());
      case ('POST', '/orders/o1/payment/confirm'):
        status = 'succeeded';
        return _json(orderPayment());
      case ('POST', '/orders/o1/payment/reject'):
        status = 'created';
        rejectionReason = b['reason'] as String;
        return _json(orderPayment());
      case ('POST', '/payments/p1/returns'):
        final created = returnJson('sent', id: 'r2', amount: b['amountTenge'] as int);
        returns = [...returns, created];
        return _json(created, 201);
      case ('POST', '/payment-returns/r1/send'):
        returns = [returnJson('sent')];
        return _json(returns.first);
      case ('GET', '/payments'):
        final filter = r.url.queryParameters['status'];
        final shown = status != null && (filter == null || filter == status);
        return _json({
          'total': shown ? 1 : 0,
          'awaitingConfirmation': status == 'processing' ? 1 : 0,
          'receivedTenge': status == 'succeeded' ? amount : 0,
          'returnedTenge': 0,
          'commissionTenge': 0,
          'items': [
            if (shown) {'payment': payment(), 'serviceTitle': 'Сантехник', 'returns': returns},
          ],
        });
      case ('GET', '/payment-settings'):
        return _json(settings());
      case ('PUT', '/payment-settings'):
        for (final m in (b['methods'] as List).cast<Map<String, dynamic>>()) {
          m['enabled'] == true ? enabled.add(m['kind'] as String) : enabled.remove(m['kind']);
        }
        return _json(settings());
      case ('PUT', '/payment-settings/collectors/sp1'):
        collector = b['canConfirm'] as bool;
        return _json(settings());
    }
    return _json({'code': 'not_found'}, 404);
  }
}
