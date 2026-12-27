import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

/// A socket that never touches the network: the test plays the server.
class FakeSocket implements RealtimeSocket {
  Map<String, String> headers = const {};
  void Function(String)? _message;
  bool closed = false;

  @override
  void open({required url, required headers, required onConnected, required onMessage, required onClosed}) {
    this.headers = headers;
    _message = onMessage;
  }

  @override
  void send(String destination, Map<String, String> headers) {}

  @override
  void close() => closed = true;

  void signal(String topic, {String action = 'x', String? booking}) => _message!(jsonEncode({'topic': topic, 'action': action, 'bookingId': ?booking}));
}

class FakeRealtime {
  final sockets = <FakeSocket>[];
  late final client = RealtimeClient(
    RealtimeConfig.forService('https://api.example', replayPath: '/api/v1/realtime/events'),
    socket: () {
      final s = FakeSocket();
      sockets.add(s);
      return s;
    },
    pollInterval: Duration.zero,
  );

  /// One signal, past the debounce, with the re-read it causes finished.
  Future<void> signal(WidgetTester t, String topic, {String? booking}) async {
    sockets.last.signal(topic, booking: booking);
    await t.pump(const Duration(milliseconds: 400));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pumpAndSettle();
  }
}
