import 'dart:convert';

import 'package:http/http.dart' as http;

import '../restrictions/restrictions_api.dart';
import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

typedef ClientBlock = ({String reason, DateTime blockedAt, String blockedBy});

typedef ClientOverview = ({
  String subject,
  String? displayName,
  int orders,
  Map<String, int> ordersByStatus,
  DateTime? firstOrderAt,
  DateTime? lastOrderAt,
  int reviews,
  int publishedReviews,
  double? averageRating,
  int disputes,
  int openDisputes,
  ClientBlock? block,
});

typedef ClientOrder = ({
  String id,
  String orderNumber,
  String status,
  String serviceTitle,
  String partnerName,
  DateTime slotStart,
  DateTime createdAt,
  String? priceType,
  int? priceFrom,
  String? currency,

  /// Slug of the city the order was created in; null from an older server.
  String? city,
});

typedef ClientAddress = ({
  String street,
  String apartment,
  String? entrance,
  String? floor,
  int orders,
  DateTime lastUsedAt,
});

typedef ClientReview = ({
  String id,
  String orderNumber,
  int rating,
  String? comment,
  bool published,
  DateTime createdAt,

  /// Company reviewed; null from an older server.
  String? partnerName,
});

typedef ClientDispute = ({
  String id,
  String orderNumber,
  String reason,
  String status,
  DateTime createdAt,
  DateTime? resolvedAt,
});

typedef BlockedClient = ({
  String subject,
  String? displayName,
  String reason,
  DateTime blockedAt,
  String blockedBy,
});

typedef DirectoryPage<T> = ({int total, List<T> items});

/// Control client directory (ADR-017). Service-owned data only: no phone, e-mail or saved address book.
/// Every call of the four detail reads is audited server-side. [addresses] needs the
/// CLIENTS_ADDRESSES_READ permission (403 otherwise: show an honest "not permitted" state).
abstract interface class ClientDirectoryApi {
  Future<ClientOverview> overview(String subject);

  Future<DirectoryPage<ClientOrder>> orders(String subject, {int limit = 20, int offset = 0});

  Future<DirectoryPage<ClientAddress>> addresses(String subject, {int limit = 20, int offset = 0});

  Future<DirectoryPage<ClientReview>> reviews(String subject, {int limit = 20, int offset = 0});

  Future<DirectoryPage<ClientDispute>> disputes(String subject, {int limit = 20, int offset = 0});

  /// Idempotent: an already blocked client returns the existing block.
  Future<ClientBlock> block(String subject, RestrictionTerms terms);

  /// Idempotent; also fine when the client is not blocked.
  Future<void> unblock(String subject, {required String reason});

  Future<DirectoryPage<BlockedClient>> blocked({int limit = 20, int offset = 0});
}

DateTime _t(String iso) => DateTime.parse(iso);

DateTime? _tn(Object? iso) => iso == null ? null : _t(iso as String);

ClientBlock parseBlock(Map<String, dynamic> j) => (
  reason: j['reason'] as String,
  blockedAt: _t(j['blockedAt'] as String),
  blockedBy: j['blockedBy'] as String,
);

ClientOverview parseClientOverview(Map<String, dynamic> j) {
  final o = j['orders'] as Map<String, dynamic>;
  final r = j['reviews'] as Map<String, dynamic>;
  final d = j['disputes'] as Map<String, dynamic>;
  return (
    subject: j['subject'] as String,
    displayName: j['displayName'] as String?,
    orders: o['total'] as int,
    ordersByStatus: {
      for (final e in (o['byStatus'] as Map<String, dynamic>).entries)
        e.key: e.value as int,
    },
    firstOrderAt: _tn(o['firstOrderAt']),
    lastOrderAt: _tn(o['lastOrderAt']),
    reviews: r['total'] as int,
    publishedReviews: r['published'] as int,
    averageRating: (r['averageRating'] as num?)?.toDouble(),
    disputes: d['total'] as int,
    openDisputes: d['open'] as int,
    block: j['block'] == null
        ? null
        : parseBlock(j['block'] as Map<String, dynamic>),
  );
}

DirectoryPage<T> _page<T>(
  Map<String, dynamic> j,
  String key,
  T Function(Map<String, dynamic>) row,
) => (
  total: j['total'] as int,
  items: [for (final r in (j[key] as List).cast<Map<String, dynamic>>()) row(r)],
);

ClientOrder parseClientOrder(Map<String, dynamic> r) => (
  id: r['id'] as String,
  orderNumber: r['orderNumber'] as String,
  status: r['status'] as String,
  serviceTitle: r['serviceTitle'] as String,
  partnerName: r['partnerName'] as String,
  slotStart: _t(r['slotStart'] as String),
  createdAt: _t(r['createdAt'] as String),
  priceType: r['priceType'] as String?,
  priceFrom: r['priceFrom'] as int?,
  currency: r['currency'] as String?,
  city: r['city'] as String?,
);

ClientAddress parseClientAddress(Map<String, dynamic> r) => (
  street: r['street'] as String,
  apartment: r['apartment'] as String,
  entrance: r['entrance'] as String?,
  floor: r['floor'] as String?,
  orders: r['orders'] as int,
  lastUsedAt: _t(r['lastUsedAt'] as String),
);

ClientReview parseClientReview(Map<String, dynamic> r) => (
  id: r['id'] as String,
  orderNumber: r['orderNumber'] as String,
  rating: r['rating'] as int,
  comment: r['comment'] as String?,
  published: r['published'] as bool,
  createdAt: _t(r['createdAt'] as String),
  partnerName: r['partnerName'] as String?,
);

ClientDispute parseClientDispute(Map<String, dynamic> r) => (
  id: r['id'] as String,
  orderNumber: r['orderNumber'] as String,
  reason: r['reason'] as String,
  status: r['status'] as String,
  createdAt: _t(r['createdAt'] as String),
  resolvedAt: _tn(r['resolvedAt']),
);

BlockedClient parseBlockedClient(Map<String, dynamic> r) => (
  subject: r['subject'] as String,
  displayName: r['displayName'] as String?,
  reason: r['reason'] as String,
  blockedAt: _t(r['blockedAt'] as String),
  blockedBy: r['blockedBy'] as String,
);

DirectoryPage<ClientOrder> parseClientOrders(Map<String, dynamic> j) =>
    _page(j, 'items', parseClientOrder);

DirectoryPage<ClientAddress> parseClientAddresses(Map<String, dynamic> j) =>
    _page(j, 'items', parseClientAddress);

DirectoryPage<ClientReview> parseClientReviews(Map<String, dynamic> j) =>
    _page(j, 'reviews', parseClientReview);

DirectoryPage<ClientDispute> parseClientDisputes(Map<String, dynamic> j) =>
    _page(j, 'disputes', parseClientDispute);

DirectoryPage<BlockedClient> parseBlockedClients(Map<String, dynamic> j) =>
    _page(j, 'items', parseBlockedClient);

class HttpClientDirectoryApi implements ClientDirectoryApi {
  HttpClientDirectoryApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.standard,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  String _path(String subject, [String tail = '']) =>
      '/api/v1/control/clients/${Uri.encodeComponent(subject)}$tail';

  http.Request _req(String method, String path, [Map<String, String>? q]) =>
      http.Request(
          method,
          Uri.parse('$baseUrl$path').replace(
            queryParameters: q == null || q.isEmpty ? null : q,
          ),
        )
        ..headers['Accept'] = 'application/json';

  Future<Map<String, dynamic>> _get(String path, [Map<String, String>? q]) async =>
      (await controlJson(send, timeout, () => _req('GET', path, q)))!
          as Map<String, dynamic>;

  Map<String, String> _paging(int limit, int offset) => {
    'limit': '$limit',
    'offset': '$offset',
  };

  @override
  Future<ClientOverview> overview(String subject) async =>
      parseClientOverview(await _get(_path(subject)));

  @override
  Future<DirectoryPage<ClientOrder>> orders(String subject, {int limit = 20, int offset = 0}) async =>
      parseClientOrders(await _get(_path(subject, '/orders'), _paging(limit, offset)));

  @override
  Future<DirectoryPage<ClientAddress>> addresses(String subject, {int limit = 20, int offset = 0}) async =>
      parseClientAddresses(await _get(_path(subject, '/addresses'), _paging(limit, offset)));

  @override
  Future<DirectoryPage<ClientReview>> reviews(String subject, {int limit = 20, int offset = 0}) async =>
      parseClientReviews(
        await _get(_path(subject, '/feedback'), {..._paging(limit, offset), 'kind': 'reviews'}),
      );

  @override
  Future<DirectoryPage<ClientDispute>> disputes(String subject, {int limit = 20, int offset = 0}) async =>
      parseClientDisputes(
        await _get(_path(subject, '/feedback'), {..._paging(limit, offset), 'kind': 'disputes'}),
      );

  @override
  Future<ClientBlock> block(String subject, RestrictionTerms terms) async => parseBlock(
    (await controlJson(
      send,
      timeout,
      () => _req('POST', _path(subject, '/block'))
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode(restrictionFields(terms)),
    ))!
        as Map<String, dynamic>,
  );

  @override
  Future<void> unblock(String subject, {required String reason}) async {
    await controlJson(
      send,
      timeout,
      () => _req('POST', _path(subject, '/unblock'))
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode({'reason': reason.trim()}),
    );
  }

  @override
  Future<DirectoryPage<BlockedClient>> blocked({int limit = 20, int offset = 0}) async =>
      parseBlockedClients(await _get('/api/v1/control/clients/blocked', _paging(limit, offset)));
}
