import 'package:stomp_dart_client/stomp_dart_client.dart';

/// One STOMP connection attempt. A new instance per attempt: nothing of a dead socket is reused.
abstract class RealtimeSocket {
  /// [onClosed] is called at most once, whatever ends the connection.
  void open({
    required Uri url,
    required Map<String, String> headers,
    required void Function() onConnected,
    required void Function(String body) onMessage,
    required void Function(String? reason) onClosed,
  });

  void send(String destination, Map<String, String> headers);

  void close();
}

class StompRealtimeSocket implements RealtimeSocket {
  static const _queue = '/user/queue/events';
  static const _heartbeat = Duration(seconds: 10);
  StompClient? _client;
  bool _closed = false;

  @override
  void open({
    required Uri url,
    required Map<String, String> headers,
    required void Function() onConnected,
    required void Function(String body) onMessage,
    required void Function(String? reason) onClosed,
  }) {
    void closed(String? reason) {
      if (_closed) return;
      close();
      onClosed(reason);
    }

    final client = StompClient(
      config: StompConfig(
        url: url.toString(),
        stompConnectHeaders: headers,
        // Reconnecting is the client's job: every attempt needs a fresh token and its own backoff.
        reconnectDelay: Duration.zero,
        heartbeatIncoming: _heartbeat,
        heartbeatOutgoing: _heartbeat,
        onConnect: (_) {
          if (_closed) return;
          _client?.subscribe(
            destination: _queue,
            callback: (frame) {
              final body = frame.body;
              if (!_closed && body != null) onMessage(body);
            },
          );
          onConnected();
        },
        onStompError: (frame) => closed(frame.headers['message']),
        onWebSocketError: (_) => closed(null),
        onWebSocketDone: () => closed(null),
        onDisconnect: (_) => closed(null),
      ),
    );
    _client = client;
    client.activate();
  }

  @override
  void send(String destination, Map<String, String> headers) {
    final client = _client;
    if (_closed || client == null || !client.connected) return;
    client.send(destination: destination, headers: headers);
  }

  @override
  void close() {
    _closed = true;
    _client?.deactivate();
    _client = null;
  }
}
