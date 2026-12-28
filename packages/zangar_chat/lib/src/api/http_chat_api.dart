import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/message.dart';
import '../models/page.dart';
import 'chat_api.dart';

/// Sends an authenticated request; the apps pass `IdentitySession.send` (Bearer, one refresh and retry on 401).
typedef ChatSend = Future<http.Response> Function(http.BaseRequest Function() build);

class HttpChatApi implements ChatApi {
  HttpChatApi({
    required this.baseUrl,
    required this.transport,
    required this.side,
    this.timeout = const Duration(seconds: 30),
  });

  final String baseUrl;
  final ChatSend transport;
  final Duration timeout;

  @override
  final ChatSide side;

  Uri _uri(String bookingId, String suffix, [Map<String, String>? query]) {
    final root = side == ChatSide.client ? '/api/v1/booking-requests' : '/api/v1/pro/jobs';
    final uri = Uri.parse('$baseUrl$root/${Uri.encodeComponent(bookingId)}/chat$suffix');
    return query == null || query.isEmpty ? uri : uri.replace(queryParameters: query);
  }

  @override
  Future<ChatPage> page(String bookingId, {int? before, int? after}) async {
    final uri = _uri(bookingId, '', {'before': ?before?.toString(), 'after': ?after?.toString()});
    return ChatPage.fromJson(await _json('GET', uri) as Map<String, dynamic>);
  }

  @override
  Future<ChatMessage> send(String bookingId, {required String clientMessageId, required String body}) async {
    final json = await _json('POST', _uri(bookingId, '/messages'), {'clientMessageId': clientMessageId, 'body': body});
    return ChatMessage.fromJson(json as Map<String, dynamic>);
  }

  @override
  Future<void> receipts(String bookingId, {int? delivered, int? read}) async {
    await _json('PUT', _uri(bookingId, '/receipts'), {'delivered': ?delivered, 'read': ?read});
  }

  Future<Object?> _json(String method, Uri uri, [Map<String, Object?>? body]) async {
    final http.Response res;
    try {
      res = await transport(() {
        final request = http.Request(method, uri)..headers['Accept'] = 'application/json';
        if (body != null) {
          request.headers['Content-Type'] = 'application/json';
          request.body = jsonEncode(body);
        }
        return request;
      }).timeout(timeout);
    } on Object {
      // No connection, a timeout, or the session could not renew its token without network.
      throw const ChatException(0, 'offline');
    }
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return res.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    }
    var code = 'http_${res.statusCode}';
    try {
      final problem = jsonDecode(utf8.decode(res.bodyBytes));
      if (problem is Map && problem['code'] is String) code = problem['code'] as String;
    } on FormatException {
      // Not a problem body (a proxy page): the status is enough.
    }
    throw ChatException(res.statusCode, code);
  }
}
