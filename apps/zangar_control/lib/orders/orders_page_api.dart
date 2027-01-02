import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

/// One row of the paged Control order list (`GET /api/v1/control/orders`).
class OrderRowDto {
  const OrderRowDto({
    required this.id,
    required this.status,
    required this.serviceTitle,
    required this.partnerName,
    required this.clientSubject,
    required this.slot,
    required this.createdAt,
    required this.problem,
    this.orderNumber,
    this.city,
    this.specialistName,
    this.clientName,
    this.street,
    this.apartment,
    this.priceFrom,
    this.currency,
    this.problemReason,
    this.specialistRating,
    this.specialistReviews = 0,
  });

  factory OrderRowDto.fromJson(Map<String, dynamic> j) => OrderRowDto(
    id: j['id'] as String,
    orderNumber: j['orderNumber'] as String?,
    status: j['status'] as String,
    serviceTitle: j['serviceTitle'] as String,
    city: j['city'] as String?,
    partnerName: j['partnerName'] as String,
    specialistName: j['specialistName'] as String?,
    clientName: j['clientName'] as String?,
    clientSubject: j['clientSubject'] as String,
    slot: HttpDisputesApi.wall(j['slot'] as String),
    createdAt: HttpDisputesApi.wall(j['createdAt'] as String),
    street: j['street'] as String?,
    apartment: j['apartment'] as String?,
    priceFrom: (j['priceFrom'] as num?)?.toInt(),
    currency: j['currency'] as String?,
    problem: j['problem'] as bool,
    problemReason: j['problemReason'] as String?,
    specialistRating: (j['specialistRating'] as num?)?.toDouble(),
    specialistReviews: (j['specialistReviews'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String? orderNumber;
  final String status;
  final String serviceTitle;
  final String? city;
  final String partnerName;
  final String? specialistName;

  /// Profile display name; null when the client has none (show an honest absence).
  final String? clientName;
  final String clientSubject;
  /// Wall-clock times, read like the rest of the order screens.
  final DateTime slot;
  final DateTime createdAt;
  final String? street;
  final String? apartment;
  final int? priceFrom;
  final String? currency;

  /// Server-side flag: an open dispute or a live order whose slot passed over two hours ago.
  final bool problem;

  /// dispute | overdue
  final String? problemReason;

  /// Average of published reviews of the assigned specialist; null without reviews or on older servers.
  final double? specialistRating;
  final int specialistReviews;
}

/// Tab and tile counters of the monitoring screen; "today" is the Asia/Almaty day (server-computed).
class OrderSummaryCounts {
  const OrderSummaryCounts({
    required this.all,
    required this.created,
    required this.assigned,
    required this.inWork,
    required this.completed,
    required this.cancelled,
    required this.problems,
    required this.completedToday,
    required this.cancelledToday,
    this.scheduled,
  });

  factory OrderSummaryCounts.fromJson(Map<String, dynamic> j) {
    int n(String k) => (j[k] as num).toInt();
    return OrderSummaryCounts(
      all: n('all'),
      created: n('created'),
      assigned: n('assigned'),
      inWork: n('inWork'),
      completed: n('completed'),
      cancelled: n('cancelled'),
      problems: n('problems'),
      completedToday: n('completedToday'),
      cancelledToday: n('cancelledToday'),
      scheduled: (j['scheduled'] as num?)?.toInt(),
    );
  }

  final int all;
  final int created;
  final int assigned;
  final int inWork;
  final int completed;
  final int cancelled;
  final int problems;
  final int completedToday;
  final int cancelledToday;

  /// Not started yet; null on a server without the `scheduled` group.
  final int? scheduled;
}

/// What only the order details show (`GET /control/orders/{id}/details`, audited, needs ORDERS_READ).
class OrderExtras {
  const OrderExtras({this.note, this.clientName, this.clientSubject, this.specialistRating, this.specialistReviews = 0});

  factory OrderExtras.fromJson(Map<String, dynamic> j) => OrderExtras(
    note: j['note'] as String?,
    clientName: j['clientName'] as String?,
    clientSubject: j['clientSubject'] as String?,
    specialistRating: (j['specialistRating'] as num?)?.toDouble(),
    specialistReviews: (j['specialistReviews'] as num?)?.toInt() ?? 0,
  );

  final String? note;
  final String? clientName;
  final String? clientSubject;
  final double? specialistRating;
  final int specialistReviews;
}

abstract interface class OrderExtrasApi {
  Future<OrderExtras> extras(String orderId);
}

class OrderRowsPage {
  const OrderRowsPage({required this.page, required this.size, required this.total, required this.problems, required this.items, this.summary});
  final int page;
  final int size;
  final int total;
  final int problems;
  final List<OrderRowDto> items;

  /// Null on servers without the counters: tabs that need them are then not offered.
  final OrderSummaryCounts? summary;
}

abstract interface class OrdersPageApi {
  /// 1-based [page]; [size] up to 100. [from]/[to] bound the creation time.
  Future<OrderRowsPage> page({
    String? status,
    String? city,
    String? offerId,
    String? specialistId,
    DateTime? from,
    DateTime? to,
    bool? problem,
    String query = '',
    int page = 1,
    int size = 20,
    String? group,
  });
}

class HttpOrdersPageApi implements OrdersPageApi, OrderExtrasApi {
  HttpOrdersPageApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.standard,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  @override
  Future<OrderRowsPage> page({
    String? status,
    String? city,
    String? offerId,
    String? specialistId,
    DateTime? from,
    DateTime? to,
    bool? problem,
    String query = '',
    int page = 1,
    int size = 20,
    String? group,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/control/orders').replace(
      queryParameters: {
        'status': ?status,
        'group': ?group,
        'city': ?city,
        'offerId': ?offerId,
        'specialistId': ?specialistId,
        'from': ?from?.toUtc().toIso8601String(),
        'to': ?to?.toUtc().toIso8601String(),
        if (problem != null) 'problem': '$problem',
        if (query.trim().isNotEmpty) 'q': query.trim(),
        'page': '$page',
        'size': '$size',
      },
    );
    final j =
        (await controlJson(
              send,
              timeout,
              () => http.Request('GET', uri)..headers['Accept'] = 'application/json',
            ))!
            as Map<String, dynamic>;
    return OrderRowsPage(
      summary: j['summary'] == null ? null : OrderSummaryCounts.fromJson(j['summary'] as Map<String, dynamic>),
      page: j['page'] as int,
      size: j['size'] as int,
      total: j['total'] as int,
      problems: j['problems'] as int,
      items: [
        for (final r in (j['items'] as List<dynamic>).cast<Map<String, dynamic>>())
          OrderRowDto.fromJson(r),
      ],
    );
  }

  @override
  Future<OrderExtras> extras(String orderId) async => OrderExtras.fromJson(
    (await controlJson(
          send,
          timeout,
          () => http.Request('GET', Uri.parse('$baseUrl/api/v1/control/orders/$orderId/details'))..headers['Accept'] = 'application/json',
        ))!
        as Map<String, dynamic>,
  );
}
