import 'dart:convert';
import 'package:http/http.dart' as http;
import '../disputes/disputes_api.dart';
import '../events/events_api.dart';
import '../shell/insights_api.dart';

/// One order as Control sees it: every partner, no customer identity.
class ControlOrder {
  const ControlOrder({
    required this.id,
    required this.status,
    required this.serviceTitle,
    required this.partnerName,
    this.specialistName,
    required this.slot,
    required this.street,
    required this.apartment,
    required this.createdAt,
    this.latitude,
    this.longitude,
    this.orderNumber = '',
    this.priceType,
    this.priceFrom,
    this.currency,
    this.slotMinutes,
    this.specialistId,
    this.paymentIntentId,
    this.city,
    this.categoryId,
  });
  final String id;

  /// Wire value: pending | confirmed | declined | cancelled | assigned | accepted | en_route | arrived | in_progress | completed.
  final String status;
  final String serviceTitle;
  final String partnerName;
  final String? specialistName;
  final DateTime slot;
  final String street;
  final String apartment;
  final DateTime createdAt;

  /// The customer's map point, when the order carries one (shown on the KUNDE map in the detail screen).
  final double? latitude;
  final double? longitude;

  /// Human order number (`Z-…`) from the server snapshot; empty on older servers.
  final String orderNumber;

  /// Server price snapshot from creation; null on older servers. Never client-computed.
  final String? priceType;
  final int? priceFrom;
  final String? currency;

  /// Slot duration snapshot in minutes; null on older servers (end time is never invented).
  final int? slotMinutes;

  /// Assigned specialist id, when assigned (drives the specialist order history).
  final String? specialistId;

  /// Latest payment intent for the order, when one exists (drives the payment tab).
  final String? paymentIntentId;

  /// Offer city slug / category id (analytics grouping; null on older servers).
  final String? city;
  final String? categoryId;

  bool get hasMapPoint => latitude != null && longitude != null;

  String get address =>
      apartment.isEmpty || apartment == '-' ? street : '$street, $apartment';
  bool get isOpen =>
      !const {'declined', 'cancelled', 'completed'}.contains(status);
}

/// One row of the order's audit trail. The actor's subject is never shown, only the role.
class AuditEvent {
  const AuditEvent({
    required this.action,
    required this.actorRole,
    this.fromStatus,
    required this.toStatus,
    this.detail,
    required this.at,
  });
  final String action;
  final String actorRole;
  final String? fromStatus;
  final String toStatus;
  final String? detail;
  final DateTime at;
}

class ControlPhoto {
  const ControlPhoto({
    required this.id,
    required this.kind,
    required this.sizeBytes,
  });
  final String id;
  final String kind;
  final int sizeBytes;
}

/// One priced line of a specialist estimate (server recomputes line totals).
class ControlEstimateLine {
  const ControlEstimateLine({
    required this.id,
    required this.kind,
    required this.title,
    required this.qty,
    required this.unit,
    required this.unitPriceTenge,
    required this.lineTotalTenge,
  });
  final String id;
  final String kind; // service | material
  final String title;
  final int qty;
  final String unit;
  final int unitPriceTenge;
  final int lineTotalTenge;
}

/// A specialist estimate (`estimate`) or extra work (`extra`) on an order, read-only for Control.
class ControlEstimate {
  const ControlEstimate({
    required this.id,
    required this.kind,
    required this.title,
    required this.amountTenge,
    this.note,
    required this.status,
    required this.createdAt,
    this.decidedAt,
    this.lines = const [],
  });
  final String id;
  final String kind;
  final String title;
  final int amountTenge;
  final String? note;
  final String status; // proposed | approved | rejected | withdrawn
  final DateTime createdAt;
  final DateTime? decidedAt;
  final List<ControlEstimateLine> lines;
}

/// One settlement leg of a payment intent (Control read, slot 048).
class SettlementEntry {
  const SettlementEntry({required this.kind, required this.amountTenge, this.provider, this.createdAt});
  final String kind; // partner_payable | platform_commission | partner_clawback | …
  final int amountTenge;
  final String? provider;
  final DateTime? createdAt;
}

/// Simulated settlement of one payment intent: server-computed net amounts plus legs.
class OrderSettlement {
  const OrderSettlement({
    required this.status,
    required this.provider,
    required this.amountTenge,
    required this.commissionTenge,
    required this.refundedTenge,
    required this.partnerPayableTenge,
    required this.platformCommissionTenge,
    required this.entries,
  });
  final String status;
  final String provider;
  final int amountTenge;
  final int commissionTenge;
  final int refundedTenge;
  final int partnerPayableTenge;
  final int platformCommissionTenge;
  final List<SettlementEntry> entries;
}

/// One payment intent in Control's finance list (slot 061). No consumer identity.
class ControlPayment {
  const ControlPayment({
    required this.intentId,
    required this.orderId,
    this.orderNumber = '',
    this.serviceTitle = '',
    this.partnerName = '',
    required this.status,
    required this.provider,
    required this.amountTenge,
    required this.commissionTenge,
    required this.refundedTenge,
    this.currency = 'KZT',
    this.createdAt,
    this.mode = 'online',
    this.method,
  });
  final String mode;
  final String? method;
  final String intentId;
  final String orderId;
  final String orderNumber;
  final String serviceTitle;
  final String partnerName;
  final String status;
  final String provider;
  final int amountTenge;
  final int commissionTenge;
  final int refundedTenge;
  final String currency;
  final DateTime? createdAt;

  bool get hasRefund => refundedTenge > 0;
}

/// One partner's simulated settlement accrual (slots 064-065): ledger legs, not transfers.
class ControlPayout {
  const ControlPayout({
    required this.partnerId,
    required this.partnerName,
    required this.payableTenge,
    required this.clawbackTenge,
    required this.netTenge,
    required this.legs,
    this.lastAt,
  });
  final String partnerId;
  final String partnerName;
  final int payableTenge;
  final int clawbackTenge;
  final int netTenge;
  final int legs;
  final DateTime? lastAt;
}

/// One accrual leg of a partner (payable or clawback) with its order number.
class PayoutLeg {
  const PayoutLeg({required this.kind, required this.amountTenge, this.provider, this.createdAt, this.orderNumber = ''});
  final String kind;
  final int amountTenge;
  final String? provider;
  final DateTime? createdAt;
  final String orderNumber;
}

/// This service's liveness as reported to Control (slot 116).
class SystemStatus {
  const SystemStatus({
    required this.service,
    required this.status,
    required this.database,
    required this.checkedAt,
    this.paymentsProvider = '',
    this.commissionBps = 0,
  });
  final String service;
  final String status; // UP | DEGRADED
  final String database; // UP | DOWN
  final DateTime checkedAt;
  final String paymentsProvider;
  final int commissionBps;
}

abstract class ControlOrdersApi {
  /// Newest first; [status] narrows the list (server side).
  Future<List<ControlOrder>> list({String? status, String? specialistId});
  Future<List<AuditEvent>> events(String id);
  Future<List<ControlPhoto>> photos(String id);

  /// Estimates and extra work proposed on the order (Control read, slot 041).
  Future<List<ControlEstimate>> estimates(String id);

  /// A fresh short-lived read URL. A credential: ask on every view, never store or log it.
  Future<String> photoViewUrl(String id, String photoId);

  /// Settlement of the order's payment intent (Control read, slot 048).
  Future<OrderSettlement> settlement(String intentId);

  /// Payment intents across orders, newest first (Control finance list, slot 061).
  Future<List<ControlPayment>> payments();

  /// Per-partner simulated settlement accruals (slot 064).
  Future<List<ControlPayout>> payouts();

  /// Accrual legs of one partner, newest first (slot 065).
  Future<List<PayoutLeg>> payoutLegs(String partnerId);

  /// This service's liveness + database ping (slot 116).
  Future<SystemStatus> systemStatus();
}

typedef DashboardBucket = ({int daysAgo, int hour, String status, int orders});
typedef DashboardSummary = ({
  DateTime asOf,
  int needsAttention,
  int clients,
  int partners,
  List<DashboardBucket> buckets,
});

abstract interface class DashboardApi {
  Future<DashboardSummary> dashboard();
}

abstract interface class OrderHistoryApi {
  Future<({List<ControlOrder> items, bool more})> history({
    required String ownerId, required bool company, required bool completed,
    required String query, required int offset, required int limit,
  });
}

abstract interface class PartnerAccrualApi {
  Future<ControlPayout?> accrual(String id);
}

abstract interface class LedgerApi {
  Future<Map<String, int>> ledgerTotals();
}

Future<Map<String,int>> readTotals(ControlOrdersApi api) async {
  if (api is! LedgerApi) return const {};
  try {
    return await (api as LedgerApi).ledgerTotals();
  } catch (_) {
    // Older deployments may lack totals. Never substitute a partial page sum.
    return const {};
  }
}

class HttpControlOrdersApi with InsightsFetch, EventsFetch implements LedgerApi, ControlOrdersApi, DashboardApi, OrderHistoryApi, PartnerAccrualApi {
  @override
  Future<Map<String,int>> ledgerTotals() async =>
      (await _get('/api/v1/control/payments/totals') as Map).cast<String,int>();

  Future<List<Map<String,dynamic>>> rules() async =>
    (await _get('/api/v1/control/payments/rules') as List).cast<Map<String,dynamic>>();

  Future<void> saveRule(Map<String,dynamic> input) async {
    await controlJson(send, timeout, () => http.Request('POST', Uri.parse('$baseUrl/api/v1/control/payments/rules'))
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(input));
  }

  Future<Map<String,dynamic>> report(Map<String,String> query) async =>
    await _get(Uri(path:'/api/v1/control/payments/report',queryParameters:query).toString()) as Map<String,dynamic>;
  @override
  Future<({List<ControlOrder> items, bool more})> history({
    required String ownerId, required bool company, required bool completed,
    required String query, required int offset, required int limit,
  }) async {
    final path = Uri(path: '/api/v1/control/order-history', queryParameters: {
      if (company) 'partnerId': ownerId else 'specialistId': ownerId,
      if (completed) 'status': 'completed',
      if (query.isNotEmpty) 'q': query,
      'offset': '$offset', 'limit': '$limit',
    });
    final body = await _get(path.toString()) as Map<String, dynamic>;
    return (items: _readOrders(body['items']), more: body['more'] as bool);
  }

  @override
  Future<DashboardSummary> dashboard() async {
    final data = await _get('/api/v1/control/dashboard') as Map<String, dynamic>;
    return (
      asOf: _w(data['asOf'] as String),
      needsAttention: data['needsAttention'] as int,
      clients: data['clients'] as int,
      partners: data['partners'] as int,
      buckets: [
        for (final row in (data['buckets'] as List).cast<Map<String, dynamic>>())
          (
            daysAgo: row['daysAgo'] as int,
            hour: row['hour'] as int,
            status: row['status'] as String,
            orders: row['orders'] as int,
          ),
      ],
    );
  }

  HttpControlOrdersApi({
    required this.baseUrl,
    required this.send,
    this.timeout = const Duration(seconds: 100),
  });
  @override final String baseUrl;
  @override final AuthorizedSend send;
  @override final Duration timeout;

  Future<Object?> _get(String path) => controlJson(
    send,
    timeout,
    () => http.Request('GET', Uri.parse('$baseUrl$path'))
      ..headers['Accept'] = 'application/json',
  );

  static DateTime _w(String iso) => HttpDisputesApi.wall(iso);

  @override
  Future<List<ControlOrder>> list({String? status, String? specialistId}) async {
    final filters = {
      'status': ?status,
      'specialistId': ?specialistId,
    };
    final body = await _get(Uri(
      path: '/api/v1/control/booking-requests',
      queryParameters: filters.isEmpty ? null : filters,
    ).toString());
    return _readOrders(body);
  }

  List<ControlOrder> _readOrders(Object? body) {
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        ControlOrder(
          id: j['id'] as String,
          status: j['status'] as String,
          serviceTitle: j['serviceTitle'] as String,
          partnerName: j['partnerName'] as String,
          specialistName: j['specialistName'] as String?,
          specialistId: j['specialistId'] as String?,
          paymentIntentId: j['paymentIntentId'] as String?,
          city: j['city'] as String?,
          categoryId: j['categoryId'] as String?,
          slot: _w(j['slot'] as String),
          street: (j['street'] as String?) ?? '',
          apartment: (j['apartment'] as String?) ?? '',
          createdAt: _w(j['createdAt'] as String),
          latitude: (j['latitude'] as num?)?.toDouble(),
          longitude: (j['longitude'] as num?)?.toDouble(),
          orderNumber: (j['orderNumber'] as String?) ?? '',
          priceType: j['priceType'] as String?,
          priceFrom: (j['priceFrom'] as num?)?.toInt(),
          currency: j['currency'] as String?,
          slotMinutes: (j['slotMinutes'] as num?)?.toInt(),
        ),
    ];
  }

  @override
  Future<List<AuditEvent>> events(String id) async {
    final body = await _get('/api/v1/control/booking-requests/$id/events');
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        AuditEvent(
          action: j['action'] as String,
          actorRole: j['actorRole'] as String,
          fromStatus: j['fromStatus'] as String?,
          toStatus: j['toStatus'] as String,
          detail: j['detail'] as String?,
          at: _w(j['at'] as String),
        ),
    ];
  }

  @override
  Future<List<ControlPhoto>> photos(String id) async {
    final body = await _get('/api/v1/control/booking-requests/$id/photos');
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        if (j['status'] == 'uploaded')
          ControlPhoto(
            id: j['id'] as String,
            kind: (j['kind'] as String?) ?? 'evidence',
            sizeBytes: ((j['sizeBytes'] as num?) ?? 0).toInt(),
          ),
    ];
  }

  @override
  Future<List<ControlEstimate>> estimates(String id) async {
    final body = await _get('/api/v1/control/booking-requests/$id/estimates');
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        ControlEstimate(
          id: j['id'] as String,
          kind: (j['kind'] as String?) ?? 'estimate',
          title: (j['title'] as String?) ?? '',
          amountTenge: ((j['amountTenge'] as num?) ?? 0).toInt(),
          note: j['note'] as String?,
          status: (j['status'] as String?) ?? 'proposed',
          createdAt: _w(j['createdAt'] as String),
          decidedAt: j['decidedAt'] == null
              ? null
              : _w(j['decidedAt'] as String),
          lines: [
            for (final l
                in ((j['lines'] as List<dynamic>?) ?? const [])
                    .cast<Map<String, dynamic>>())
              ControlEstimateLine(
                id: l['id'] as String,
                kind: (l['kind'] as String?) ?? 'service',
                title: (l['title'] as String?) ?? '',
                qty: ((l['qty'] as num?) ?? 0).toInt(),
                unit: (l['unit'] as String?) ?? '',
                unitPriceTenge: ((l['unitPriceTenge'] as num?) ?? 0).toInt(),
                lineTotalTenge: ((l['lineTotalTenge'] as num?) ?? 0).toInt(),
              ),
          ],
        ),
    ];
  }

  @override
  Future<String> photoViewUrl(String id, String photoId) async =>
      ((await _get('/api/v1/control/booking-requests/$id/photos/$photoId/view'))
              as Map<String, dynamic>)['url']
          as String;

  @override
  Future<List<ControlPayment>> payments() async {
    final body = await _get('/api/v1/control/payments');
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        ControlPayment(
          intentId: j['intentId'] as String,
          orderId: j['orderId'] as String,
          orderNumber: (j['orderNumber'] as String?) ?? '',
          serviceTitle: (j['serviceTitle'] as String?) ?? '',
          partnerName: (j['partnerName'] as String?) ?? '',
          status: j['status'] as String,
          provider: j['provider'] as String,
          amountTenge: (j['amountTenge'] as num).toInt(),
          commissionTenge: (j['commissionTenge'] as num).toInt(),
          refundedTenge: (j['refundedTenge'] as num).toInt(),
          currency: (j['currency'] as String?) ?? 'KZT',
          createdAt: j['createdAt'] == null ? null : _w(j['createdAt'] as String),
          mode: (j['mode'] as String?) ?? 'online',
          method: j['method'] as String?,
        ),
    ];
  }

  @override
  Future<List<ControlPayout>> payouts() => _payouts('/api/v1/control/payments/payouts');

  @override
  Future<ControlPayout?> accrual(String id) async {
    final rows = await _payouts(Uri(path: '/api/v1/control/payments/payouts', queryParameters: {'partnerId': id}).toString());
    if (rows.isEmpty) return null;
    // Older servers ignore the filter and may return an unrelated top-500 list.
    if (rows.length != 1 || rows.single.partnerId != id) throw const FormatException('Unexpected accrual scope');
    return rows.single;
  }

  Future<List<ControlPayout>> _payouts(String path) async {
    final body = await _get(path);
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        ControlPayout(
          partnerId: j['partnerId'] as String,
          partnerName: j['partnerName'] as String,
          payableTenge: (j['payableTenge'] as num).toInt(),
          clawbackTenge: (j['clawbackTenge'] as num).toInt(),
          netTenge: (j['netTenge'] as num).toInt(),
          legs: (j['legs'] as num).toInt(),
          lastAt: j['lastAt'] == null ? null : _w(j['lastAt'] as String),
        ),
    ];
  }

  @override
  Future<List<PayoutLeg>> payoutLegs(String partnerId) async {
    final body = await _get('/api/v1/control/payments/payouts/$partnerId/legs');
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        PayoutLeg(
          kind: j['kind'] as String,
          amountTenge: (j['amountTenge'] as num).toInt(),
          provider: j['provider'] as String?,
          createdAt: j['createdAt'] == null ? null : _w(j['createdAt'] as String),
          orderNumber: (j['orderNumber'] as String?) ?? '',
        ),
    ];
  }

  @override
  Future<SystemStatus> systemStatus() async {
    final j = await _get('/api/v1/control/system/status') as Map<String, dynamic>;
    return SystemStatus(
      service: j['service'] as String,
      status: j['status'] as String,
      database: j['database'] as String,
      checkedAt: _w(j['checkedAt'] as String),
      paymentsProvider: (j['paymentsProvider'] as String?) ?? '',
      commissionBps: ((j['commissionBps'] as num?) ?? 0).toInt(),
    );
  }

  @override
  Future<OrderSettlement> settlement(String intentId) async {
    final j = await _get('/api/v1/control/payments/$intentId/settlement') as Map<String, dynamic>;
    return OrderSettlement(
      status: j['status'] as String,
      provider: j['provider'] as String,
      amountTenge: (j['amountTenge'] as num).toInt(),
      commissionTenge: (j['commissionTenge'] as num).toInt(),
      refundedTenge: (j['refundedTenge'] as num).toInt(),
      partnerPayableTenge: (j['partnerPayableTenge'] as num).toInt(),
      platformCommissionTenge: (j['platformCommissionTenge'] as num).toInt(),
      entries: [
        for (final e in (j['entries'] as List<dynamic>).cast<Map<String, dynamic>>())
          SettlementEntry(
            kind: e['kind'] as String,
            amountTenge: (e['amountTenge'] as num).toInt(),
            provider: e['provider'] as String?,
            createdAt: e['createdAt'] == null ? null : _w(e['createdAt'] as String),
          ),
      ],
    );
  }
}
