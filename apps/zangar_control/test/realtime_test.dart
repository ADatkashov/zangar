import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/auth/control_auth.dart';
import 'package:zangar_control/auth/web_session.dart';
import 'package:zangar_control/orders/master_location_api.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/realtime/control_realtime.dart';
import 'package:zangar_control/shell/overview_screen.dart';
import 'package:zangar_control/ui/order_master_location.dart';
import 'package:zangar_control/ui/orders_screen.dart';
import 'package:zangar_control/ui/paged_view.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import 'orders_test.dart' show FakeOrders;
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

class FakeSocket implements RealtimeSocket {
  Uri? url;
  Map<String, String> headers = const {};
  void Function(String)? message;
  bool closed = false;

  @override
  void open({required url, required headers, required onConnected, required onMessage, required onClosed}) {
    this.url = url;
    this.headers = headers;
    message = onMessage;
  }

  @override
  void send(String destination, Map<String, String> headers) {}

  @override
  void close() => closed = true;

  void signal(String topic, {String action = 'x', String? booking}) =>
      message!(jsonEncode({'topic': topic, 'action': action, 'bookingId': ?booking}));
}

class Live {
  Live() {
    client = RealtimeClient(
      RealtimeConfig.forService('https://console.example', replayPath: '/api/v1/control/realtime/events'),
      socket: () {
        final socket = FakeSocket();
        sockets.add(socket);
        return socket;
      },
      pollInterval: Duration.zero,
    );
  }

  final sockets = <FakeSocket>[];
  late final RealtimeClient client;

  /// Delivers one signal and lets the debounce and the re-read finish.
  Future<void> push(WidgetTester t, String topic, {String? booking}) async {
    sockets.last.signal(topic, booking: booking);
    await t.pump(const Duration(milliseconds: 301));
    await t.pump();
  }

  Future<void> show(WidgetTester t, Widget home) async {
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        builder: (context, child) => RealtimeHost(client: client, signedIn: true, child: child!),
        home: home,
      ),
    );
    await t.pumpAndSettle();
    // Connected and caught up: the resync refresh is over before a test changes anything.
    sockets.last.signal('session', action: 'ready');
    await t.pump(const Duration(milliseconds: 301));
    await t.pumpAndSettle();
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    client.dispose();
  }
}

ControlOrder renamed(String title) => ControlOrder(
  id: 'o1',
  status: 'completed',
  serviceTitle: title,
  partnerName: 'Мастер ТОО',
  specialistName: 'Ерлан',
  slot: DateTime(2026, 12, 8, 10),
  street: 'Абая 10',
  apartment: '25',
  createdAt: DateTime(2026, 12, 7, 9),
);

class ChangingOrders extends FakeOrders {
  String title = 'Электрик';
  bool broken = false;

  @override
  Future<List<ControlOrder>> list({String? status, String? specialistId}) async {
    if (broken) throw StateError('offline');
    return [renamed(title)];
  }
}

void main() {
  testWidgets('orders re-read without a skeleton, keep the search text and survive a failed read', (t) async {
    final live = Live();
    final api = ChangingOrders();
    await live.show(t, OrdersScreen(api: api));
    await t.enterText(find.byKey(const Key('orders-search')), 'а');
    await t.pumpAndSettle();
    expect(find.text('Электрик'), findsWidgets);

    api.title = 'Сантехник';
    live.sockets.last.signal('order');
    await t.pump(const Duration(milliseconds: 301));
    expect(find.byType(ZSkeleton), findsNothing);
    await t.pumpAndSettle();
    expect(find.text('Сантехник'), findsWidgets);
    expect(find.text('а'), findsOneWidget);

    api.broken = true;
    await live.push(t, 'order');
    expect(find.text('Сантехник'), findsWidgets);
    expect(find.byKey(const Key('orders-failed')), findsNothing);
    await live.close(t);
  });

  testWidgets('a paged list reads the page it is on again and ignores other topics', (t) async {
    final live = Live();
    final offsets = <int>[];
    var label = 'a';
    await live.show(
      t,
      Scaffold(
        body: PagedView<int>(
          topics: const {RealtimeTopics.review},
          pageSize: 2,
          emptyText: 'empty',
          fetch: (offset, limit) async {
            offsets.add(offset);
            return (total: 4, items: [offset, offset + 1]);
          },
          itemBuilder: (context, i) => Text('$label$i'),
        ),
      ),
    );
    await t.tap(find.byKey(const Key('paged-next')));
    await t.pumpAndSettle();
    offsets.clear();

    await live.push(t, 'order');
    expect(offsets, isEmpty);

    label = 'b';
    await live.push(t, 'review');
    expect(offsets, [2]);
    expect(find.byType(ZSkeleton), findsNothing);
    expect(find.text('b2'), findsOneWidget);
    await live.close(t);
  });

  testWidgets('the master location shows only while shared and follows its own order', (t) async {
    final live = Live();
    var sharing = false;
    var reads = 0;
    final api = MasterLocationApi(
      baseUrl: 'https://console.example',
      send: (build) async {
        reads++;
        final request = build();
        expect(request.url.path, '/api/v1/control/orders/o1/master-location');
        return http.Response(
          jsonEncode({
            'sharing': sharing,
            'latitude': sharing ? 43.2 : null,
            'longitude': sharing ? 76.9 : null,
            'accuracyMeters': sharing ? 12 : null,
            'recordedAt': sharing ? '2026-12-27T05:00:00Z' : null,
          }),
          200,
        );
      },
    );
    await live.show(t, Scaffold(body: OrderMasterLocation(orderId: 'o1', api: api)));
    expect(find.byKey(const Key('detail-master-location')), findsNothing);

    sharing = true;
    reads = 0;
    await live.push(t, 'location', booking: 'another');
    expect(reads, 0);
    await live.push(t, 'location', booking: 'o1');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('detail-master-location')), findsOneWidget);
    expect(find.textContaining('27.12.2026, 10:00'), findsOneWidget);
    expect(find.textContaining('±12'), findsOneWidget);

    sharing = false;
    await live.push(t, 'order', booking: 'o1');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('detail-master-location')), findsNothing);
    await live.close(t);
  });

  testWidgets('an open order and the dashboard re-read without skeletons', (t) async {
    final live = Live();
    final api = ChangingOrders();
    await live.show(t, OrderDetailScreen(order: renamed('Электрик'), api: api));
    api.title = 'Сантехник';
    live.sockets.last.signal('order', booking: 'o1');
    await t.pump(const Duration(milliseconds: 301));
    expect(find.byType(ZSkeleton), findsNothing);
    await t.pumpAndSettle();
    expect(find.text('Сантехник'), findsWidgets);
    await live.close(t);

    final dashboard = Live();
    final disputes = FakeApi([dispute()]);
    await dashboard.show(
      t,
      Scaffold(body: OverviewScreen(disputes: disputes, support: FakeSupport(), orders: api, onDisputes: () {}, onSupport: () {})),
    );
    final before = find.byType(ZSkeleton).evaluate().length;
    dashboard.sockets.last.signal('order');
    await t.pump(const Duration(milliseconds: 301));
    expect(find.byType(ZSkeleton).evaluate().length, before);
    await t.pumpAndSettle();
    expect(find.byType(ZSkeleton).evaluate().length, before);
    await dashboard.close(t);
  });

  testWidgets('the connection lives only while the operator is signed in, with no token on the web', (t) async {
    final live = Live();
    final web = ControlWebSession(
      Uri.parse('https://console.example'),
      (_) {},
      client: MockClient(
        (request) async => request.url.path == '/logout'
            ? http.Response('', 204)
            : http.Response('{}', 200, headers: {'x-csrf-token': 'csrf'}),
      ),
    );
    final auth = ControlAuth.web(web);
    await t.pumpWidget(ControlRealtimeHost(client: live.client, auth: auth, child: const SizedBox()));
    expect(live.client.isStarted, isFalse);
    expect(live.sockets, isEmpty);

    await auth.bootstrap();
    await t.pump();
    expect(live.client.isStarted, isTrue);
    expect(live.sockets.single.url, Uri.parse('wss://console.example/ws'));
    expect(live.sockets.single.headers, isEmpty);

    await auth.signOut();
    await t.pump();
    expect(live.client.isStarted, isFalse);
    expect(live.sockets.single.closed, isTrue);
    await live.close(t);
  });
}
