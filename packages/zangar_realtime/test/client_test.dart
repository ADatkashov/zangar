import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_realtime/zangar_realtime.dart';

class FakeSocket implements RealtimeSocket {
  Uri? url;
  Map<String, String> headers = const {};
  void Function(String)? message;
  void Function(String?)? ended;
  final sent = <(String, Map<String, String>)>[];
  bool closed = false;

  @override
  void open({required url, required headers, required onConnected, required onMessage, required onClosed}) {
    this.url = url;
    this.headers = headers;
    message = onMessage;
    ended = onClosed;
  }

  @override
  void send(String destination, Map<String, String> headers) => sent.add((destination, headers));

  @override
  void close() => closed = true;

  void signal(String topic, {int? id, String action = 'x', String? booking}) =>
      message!(jsonEncode({'id': ?id, 'topic': topic, 'action': action, 'bookingId': ?booking}));

  void ready() => signal('session', action: 'ready');
}

String jwt(DateTime expires) =>
    'h.${base64Url.encode(utf8.encode(jsonEncode({'exp': expires.millisecondsSinceEpoch ~/ 1000})))}.s';

void main() {
  late List<FakeSocket> sockets;
  late List<RealtimeEventKind> observed;
  late List<Uri> gets;
  late List<RealtimeSignal> signals;
  late Map<String, dynamic> page;

  RealtimeClient client(FakeAsync async, {bool signedToken = true, Duration poll = const Duration(seconds: 20)}) {
    final start = DateTime.utc(2027);
    final made = RealtimeClient(
      RealtimeConfig.forService(
        'https://api.example',
        observer: (kind, elapsed) => observed.add(kind),
        replayPath: '/api/v1/realtime/events',
        token: signedToken
            ? ({bool forceRefresh = false}) async {
                return jwt(start.add(async.elapsed).add(const Duration(seconds: 300)));
              }
            : null,
        get: (url) async {
          gets.add(url);
          return http.Response(jsonEncode(page), 200);
        },
      ),
      socket: () {
        final socket = FakeSocket();
        sockets.add(socket);
        return socket;
      },
      pollInterval: poll,
      now: () => start.add(async.elapsed),
    );
    made.signals.listen(signals.add);
    return made;
  }

  setUp(() {
    observed = [];
    sockets = [];
    gets = [];
    signals = [];
    page = {'events': <Object>[], 'cursor': '7.1', 'reset': false};
  });

  test(
    'connects over TLS with the token in the frame, never in the address',
    () => fakeAsync((async) {
      client(async).start();
      async.flushMicrotasks();
      expect(sockets.single.url.toString(), 'wss://api.example/ws');
      expect(sockets.single.headers['Authorization'], startsWith('Bearer h.'));
    }),
  );

  test(
    'reconnects with growing delays and replays from the cursor without duplicates',
    () => fakeAsync((async) {
      final c = client(async, poll: Duration.zero)..start();
      async.flushMicrotasks();
      sockets.single.ready();
      async.flushMicrotasks();
      expect(c.connected.value, isTrue);
      expect(observed, contains(RealtimeEventKind.ready));
      sockets.single.signal('order', id: 5);
      sockets.single.signal('order', id: 5);
      expect(signals.where((s) => s.topic == 'order'), hasLength(1));

      page = {
        'events': [
          {'id': 5, 'topic': 'order', 'action': 'x'},
          {'id': 6, 'topic': 'chat', 'action': 'y'},
        ],
        'cursor': '9.2',
        'reset': false,
      };
      sockets.single.ended!(null);
      expect(c.connected.value, isFalse);
      async.elapse(const Duration(seconds: 1));
      expect(sockets, hasLength(2));
      signals.clear();
      sockets.last.ready();
      async.flushMicrotasks();
      expect(gets.last.queryParameters['cursor'], '7.1');
      expect(signals.map((s) => s.topic), ['chat']);
      // A message of the dead socket changes nothing.
      sockets.first.signal('order', id: 99);
      expect(signals, hasLength(1));
    }),
  );

  test(
    'a gap that cannot be replayed re-reads everything',
    () => fakeAsync((async) {
      client(async, poll: Duration.zero).start();
      async.flushMicrotasks();
      sockets.single.ready();
      async.flushMicrotasks();
      signals.clear();
      page = {'events': <Object>[], 'cursor': '1.1', 'reset': true};
      sockets.single.ended!(null);
      async.elapse(const Duration(seconds: 1));
      sockets.last.ready();
      async.flushMicrotasks();
      expect(signals.single.topic, RealtimeTopics.refresh);
    }),
  );

  test(
    'renews the token before it expires',
    () => fakeAsync((async) {
      client(async, poll: Duration.zero).start();
      async.flushMicrotasks();
      sockets.single.ready();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 260));
      expect(sockets.single.sent.single.$1, '/app/session.refresh');
      expect(sockets, hasLength(1));
    }),
  );

  test(
    'without a token of its own the cursor still moves on',
    () => fakeAsync((async) {
      client(async, signedToken: false, poll: Duration.zero).start();
      async.flushMicrotasks();
      sockets.single.ready();
      async.flushMicrotasks();
      async.elapse(const Duration(minutes: 9));
      expect(gets, hasLength(3));
      expect(gets.last.queryParameters['cursor'], '7.1');
      expect(sockets.single.sent, isEmpty);
    }),
  );

  test(
    'reads the channel starts are marked as background work',
    () => fakeAsync((async) {
      final c = client(async, poll: Duration.zero)..start();
      async.flushMicrotasks();
      bool? marked;
      c.subscribe(topics: {'order'}, onRefresh: () async => marked = isRealtimeRefresh);
      sockets.single.signal('order', id: 1);
      async.elapse(const Duration(seconds: 1));
      expect(marked, isTrue);
      expect(isRealtimeRefresh, isFalse);
    }),
  );

  test(
    'polls while there is no connection',
    () => fakeAsync((async) {
      client(async).start();
      async.elapse(const Duration(seconds: 41));
      expect(signals.where((s) => s.action == 'poll'), hasLength(2));
    }),
  );

  test(
    'background closes the socket and timers; foreground returns',
    () => fakeAsync((async) {
      final c = client(async)..start();
      async.flushMicrotasks();
      sockets.single.ready();
      c.pause();
      expect(sockets.single.closed, isTrue);
      async.elapse(const Duration(minutes: 10));
      expect(sockets, hasLength(1));
      expect(async.pendingTimers, isEmpty);
      c.resume();
      async.flushMicrotasks();
      expect(sockets, hasLength(2));
    }),
  );

  test(
    'sign-out forgets the previous person: no timers, no cursor',
    () => fakeAsync((async) {
      final c = client(async)..start();
      async.flushMicrotasks();
      sockets.single.ready();
      async.flushMicrotasks();
      c.stop();
      expect(sockets.single.closed, isTrue);
      expect(async.pendingTimers, isEmpty);
      gets.clear();
      c.start();
      async.flushMicrotasks();
      sockets.last.ready();
      async.flushMicrotasks();
      expect(gets.single.queryParameters, isEmpty);
    }),
  );

  test(
    'an attempt that hangs is abandoned',
    () => fakeAsync((async) {
      client(async, poll: Duration.zero).start();
      async.elapse(const Duration(seconds: 17));
      expect(sockets.length, greaterThan(1));
      expect(sockets.first.closed, isTrue);
    }),
  );

  test(
    'a burst reloads once, a signal during a reload reloads once more',
    () => fakeAsync((async) {
      final c = client(async, poll: Duration.zero)..start();
      async.flushMicrotasks();
      var loads = 0;
      var gate = Completer<void>();
      c.subscribe(
        topics: {'order'},
        bookingId: () => 'b1',
        onRefresh: () {
          loads++;
          return gate.future;
        },
      );
      final s = sockets.single;
      s.signal('order', id: 1, booking: 'b1');
      s.signal('order', id: 2, booking: 'b1');
      s.signal('order', id: 3, booking: 'other');
      s.signal('chat', id: 4, booking: 'b1');
      async.elapse(const Duration(seconds: 1));
      expect(loads, 1);
      s.signal('order', id: 5, booking: 'b1');
      async.elapse(const Duration(seconds: 1));
      expect(loads, 1);
      gate.complete();
      gate = Completer<void>()..complete();
      async.flushMicrotasks();
      expect(loads, 2);
    }),
  );

  test(
    'a replay that never answers still refreshes the screens',
    () => fakeAsync((async) {
      final made = RealtimeClient(
        RealtimeConfig.forService('https://api.example', replayPath: '/api/v1/realtime/events', get: (_) => Completer<http.Response>().future),
        socket: () {
          final socket = FakeSocket();
          sockets.add(socket);
          return socket;
        },
        pollInterval: Duration.zero,
      );
      made.signals.listen(signals.add);
      made.start();
      async.flushMicrotasks();
      sockets.single.ready();
      async.elapse(const Duration(seconds: 29));
      expect(signals, isEmpty);
      async.elapse(const Duration(seconds: 2));
      expect(signals.single.action, const RealtimeSignal.refresh().action);
    }),
  );
}
