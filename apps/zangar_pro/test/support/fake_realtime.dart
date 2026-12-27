import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_realtime/zangar_realtime.dart';

class FakeSocket implements RealtimeSocket {
  void Function(String)? _message;
  bool closed = false;

  @override
  void open({required url, required headers, required onConnected, required onMessage, required onClosed}) =>
      _message = onMessage;

  @override
  void send(String destination, Map<String, String> headers) {}

  @override
  void close() => closed = true;

  void signal(String topic, {String action = 'x', String? booking}) =>
      _message!(jsonEncode({'topic': topic, 'action': action, 'bookingId': ?booking}));

  void ready() => signal('session', action: 'ready');
}

/// A client on fake sockets, without the polling fallback: only signals of the test move the screens.
(RealtimeClient, List<FakeSocket>) fakeRealtime() {
  final sockets = <FakeSocket>[];
  final client = RealtimeClient(
    RealtimeConfig.forService(
      'https://api.test',
      replayPath: '/api/v1/realtime/events',
      get: (_) async => http.Response(jsonEncode({'events': <Object>[], 'cursor': '1', 'reset': false}), 200),
    ),
    socket: () {
      final socket = FakeSocket();
      sockets.add(socket);
      return socket;
    },
    pollInterval: Duration.zero,
  );
  return (client, sockets);
}
