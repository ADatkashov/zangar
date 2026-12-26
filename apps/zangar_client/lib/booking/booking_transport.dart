import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart' show SlotTaken;

/// Sends an authenticated request. The real app passes `IdentitySession.send` (Bearer token from the shared Identity SDK, one refresh
/// and retry on 401). Tests pass a function over a fake server.
typedef AuthorizedSend = Future<http.Response> Function(
  http.BaseRequest Function() build,
);

/// The server answered with an error that has no dedicated client meaning (problem body: code, message, correlationId).
class BookingApiException implements Exception {
  const BookingApiException(this.status, this.code, [this.correlationId]);
  final int status;
  final String code;
  final String? correlationId;
  @override
  String toString() => 'BookingApiException($status, $code, $correlationId)';
}

class BookingTransport {
  const BookingTransport(this.baseUrl, this.send, this.timeout);

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  static const jsonHeaders = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  Uri uri(String path, [Map<String, String>? q]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: q);

  Future<Object?> json(
    http.BaseRequest Function() build, {
    Set<int> ok = const {200, 201},
  }) async {
    final res = await send(build).timeout(timeout);
    if (ok.contains(res.statusCode)) {
      return res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    }
    String code = 'http_${res.statusCode}';
    String? cid;
    try {
      final p = jsonDecode(utf8.decode(res.bodyBytes));
      if (p is Map) {
        code = (p['code'] as String?) ?? code;
        cid = p['correlationId'] as String?;
      }
    } on FormatException {
      // not a problem body (proxy page, cold start): keep the status-based code
    }
    if (res.statusCode == 409 && code == 'slot_taken') throw const SlotTaken();
    throw BookingApiException(res.statusCode, code, cid);
  }

  /// The signed-in user's city, asked every time so nothing carries over between accounts; [fallback] without one.
  Future<String> profileCity(String fallback) async {
    try {
      return (await json(() => get(uri('/api/v1/me/profile'))) as Map<String, dynamic>)['city'] as String? ?? fallback;
    } on BookingApiException catch (e) {
      if (e.status == 401 || e.status == 404) return fallback; // guest, or no profile
      rethrow;
    }
  }

  /// Loads, one by one, the services that bookings name and [known] does not hold.
  Future<void> loadMissing(List<dynamic> bookings, Iterable<String> known, Future<Object> Function(String id) load) async {
    final ids = {for (final b in bookings) (b as Map<String, dynamic>)['serviceId'] as String};
    for (final id in ids.difference(known.toSet())) {
      await load(id);
    }
  }

  http.Request get(Uri u) =>
      http.Request('GET', u)..headers['Accept'] = 'application/json';
}
