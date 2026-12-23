import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';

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
}

typedef OrderRowsPage = ({
  int page,
  int size,
  int total,
  int problems,
  List<OrderRowDto> items,
});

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
  });
}

class HttpOrdersPageApi implements OrdersPageApi {
  HttpOrdersPageApi({
    required this.baseUrl,
    required this.send,
    this.timeout = const Duration(seconds: 20),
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
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/control/orders').replace(
      queryParameters: {
        'status': ?status,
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
    return (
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
}
