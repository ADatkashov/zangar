import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/auth/biz_auth.dart';
import 'package:zangar_business/onboarding/onboarding_flow.dart';
import 'package:zangar_business/orders/master_location.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/realtime/business_realtime.dart';
import 'package:zangar_business/ui/incoming_order_screen.dart';
import 'package:zangar_business/ui/master_location_card.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_business/ui/queue_screen.dart';
import 'package:zangar_business/ui/schedule_screen.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import 'onboarding_flow_test.dart' show apiFor, applicationFor;
import 'order_fixtures.dart';

class _Socket implements RealtimeSocket {
  void Function(String)? message;
  bool closed = false;

  @override
  void open({required url, required headers, required onConnected, required onMessage, required onClosed}) => message = onMessage;

  @override
  void send(String destination, Map<String, String> headers) {}

  @override
  void close() => closed = true;
}

class _Live {
  final sockets = <_Socket>[];
  int _id = 0;
  late final client = RealtimeClient(
    RealtimeConfig.forService('https://api.example', replayPath: '/r'),
    socket: () {
      final socket = _Socket();
      sockets.add(socket);
      return socket;
    },
    pollInterval: Duration.zero,
    // The fake never answers 'ready', so the watchdog must not replace the socket during a test.
    connectTimeout: const Duration(days: 1),
  );

  Future<void> signal(WidgetTester tester, String topic, {String? booking}) async {
    sockets.last.message!(jsonEncode({'id': ++_id, 'topic': topic, 'action': 'x', 'bookingId': ?booking}));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  Widget app(Widget home, {bool signedIn = true}) => MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    locale: const Locale('ru'),
    builder: (context, child) => RealtimeHost(client: client, signedIn: signedIn, child: child!),
    home: home,
  );

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    client.dispose();
  }
}

class _LocatedApi extends FakeApi implements MasterLocationApi {
  _LocatedApi(super.orders);
  MasterLocation? location;

  @override
  Future<MasterLocation?> masterLocation(String orderId) async => location;
}

class _Session implements IdentitySession {
  @override
  Future<String> accessToken({bool forceRefresh = false}) async => 't';

  @override
  Stream<AuthState> get states => const Stream.empty();

  @override
  Stream<IdentityEvent> get events => const Stream.empty();

  @override
  Future<void> logout() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('the queue re-reads silently on an order signal', (tester) async {
    final live = _Live();
    final api = FakeApi([order(OrderStatus.pending)]);
    await tester.pumpWidget(live.app(Scaffold(body: QueueScreen(api: api))));
    await tester.pumpAndSettle();
    final calls = api.listCalls;
    api.orders = [order(OrderStatus.pending), order(OrderStatus.pending, id: 'o2', title: 'Сантехник')];

    await live.signal(tester, RealtimeTopics.order, booking: 'o2');

    expect(api.listCalls, calls + 1);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Сантехник'), findsOneWidget);
    await live.close(tester);
  });

  testWidgets('an incoming order taken elsewhere cannot be accepted any more', (tester) async {
    final live = _Live();
    final api = FakeApi([order(OrderStatus.pending)]);
    await tester.pumpWidget(live.app(IncomingOrderScreen(api: api, order: api.orders.single, notificationsBuilder: (_) => const SizedBox())));
    await tester.pumpAndSettle();
    api.orders = [];

    await live.signal(tester, RealtimeTopics.order, booking: 'o1');

    expect(tester.widget<ButtonStyleButton>(find.byKey(const Key('incoming-accept'))).onPressed, isNull);
    await live.close(tester);
  });

  testWidgets('the order screen shows the new status, ignoring signals of other orders', (tester) async {
    final live = _Live();
    final api = FakeApi([order(OrderStatus.confirmed, sp: 'sp1')]);
    await tester.pumpWidget(live.app(OrderScreen(api: api, order: api.orders.single)));
    await tester.pumpAndSettle();
    final calls = api.listCalls;
    await live.signal(tester, RealtimeTopics.order, booking: 'other');
    expect(api.listCalls, calls);

    api.orders = [order(OrderStatus.cancelled, sp: 'sp1')];
    await live.signal(tester, RealtimeTopics.order, booking: 'o1');

    expect(find.text('Отменён'), findsWidgets);
    await live.close(tester);
  });

  testWidgets('the master location card appears only while the master shares, and follows signals', (tester) async {
    final live = _Live();
    final api = _LocatedApi([order(OrderStatus.enRoute, sp: 'sp1')]);
    await tester.pumpWidget(
      live.app(Scaffold(body: MapsScope(launcher: MapsLauncher(), child: MasterLocationCard(api: api, orderId: 'o1')))),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('master-location')), findsNothing);

    api.location = MasterLocation(latitude: 43.2, longitude: 76.9, accuracyMeters: 12, recordedAt: DateTime(2026, 12, 8, 9, 30));
    await live.signal(tester, RealtimeTopics.location, booking: 'o1');
    expect(find.byKey(const Key('master-location')), findsOneWidget);
    expect(find.byKey(const Key('master-location-time')), findsOneWidget);
    expect(find.byKey(const Key('map-show')), findsOneWidget);

    // Sharing switched off sends nothing: the periodic re-read removes the card.
    api.location = null;
    await tester.pump(const Duration(minutes: 1));
    await tester.pump();
    expect(find.byKey(const Key('master-location')), findsNothing);
    await live.close(tester);
  });

  test('only a shared, complete position is read', () async {
    MasterLocationApi api(Map<String, Object?> body) => HttpMasterLocationApi(
      baseUrl: 'https://api.example',
      send: (build) async {
        expect(build().url.path, '/api/v1/partner/booking-requests/o1/master-location');
        return http.Response(jsonEncode(body), 200);
      },
    );
    expect(await api({'sharing': false}).masterLocation('o1'), isNull);
    expect(await api({'sharing': true, 'latitude': null}).masterLocation('o1'), isNull);
    final here = await api({'sharing': true, 'latitude': 43.2, 'longitude': 76.9, 'recordedAt': '2026-12-08T04:30:00Z'}).masterLocation('o1');
    expect(here!.latitude, 43.2);
    expect(here.recordedAt, isNotNull);
  });

  testWidgets('a pending application becomes active without touching the screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final live = _Live();
    var step = OnboardingStep.pending;
    await tester.pumpWidget(
      live.app(OnboardingFlow(api: apiFor(() => applicationFor(step)), onSignOut: () async {}, cabinet: (_) => const Text('cabinet'))),
    );
    await tester.pumpAndSettle();
    step = OnboardingStep.active;

    await live.signal(tester, RealtimeTopics.application);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.arrow_forward), findsOneWidget);
    await live.close(tester);
  });

  testWidgets('an edited schedule is not replaced by a reload', (tester) async {
    final live = _Live();
    final api = FakeApi([]);
    await tester.pumpWidget(live.app(ScheduleScreen(api: api)));
    await tester.pumpAndSettle();
    tester.widget<Switch>(find.byType(Switch).first).onChanged!(true);
    await tester.pump();

    await live.signal(tester, RealtimeTopics.availability);

    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
    await live.close(tester);
  });

  testWidgets('the connection follows the session: closed on sign-out', (tester) async {
    final live = _Live();
    final auth = BizAuth(session: _Session());
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: BusinessRealtime(client: live.client, auth: auth, onMembership: () async {}, child: const SizedBox()),
      ),
    );
    expect(live.sockets, isEmpty);
    await auth.completeNative();
    await tester.pump();
    await tester.pump();
    expect(live.sockets, hasLength(1));
    await auth.signOut();
    await tester.pump();
    expect(live.sockets.single.closed, isTrue);
    await live.close(tester);
  });
}
