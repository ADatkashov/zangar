import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import 'client_test.dart' show FakeSocket;

void main() {
  testWidgets('the host follows sign-in and lifecycle, and screens reload until they are removed', (tester) async {
    final sockets = <FakeSocket>[];
    final client = RealtimeClient(
      RealtimeConfig.forService('https://api.example', replayPath: '/r'),
      socket: () {
        final socket = FakeSocket();
        sockets.add(socket);
        return socket;
      },
      pollInterval: Duration.zero,
    );
    var loads = 0;
    Widget app(bool signedIn, bool shown) => RealtimeHost(
      client: client,
      signedIn: signedIn,
      child: shown
          ? RealtimeRefresh(topics: const {'order'}, onRefresh: () => loads++, child: const SizedBox())
          : const SizedBox(),
    );

    await tester.pumpWidget(app(false, true));
    expect(sockets, isEmpty);
    await tester.pumpWidget(app(true, true));
    await tester.pump();
    sockets.single.signal('order', id: 1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(loads, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(sockets.single.closed, isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(sockets, hasLength(2));

    await tester.pumpWidget(app(true, false));
    sockets.last.signal('order', id: 2);
    await tester.pump(const Duration(milliseconds: 400));
    expect(loads, 1);
    await tester.pumpWidget(app(false, false));
    expect(sockets.last.closed, isTrue);
  });
}
