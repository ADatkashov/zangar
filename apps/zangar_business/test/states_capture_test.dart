import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/onboarding/onboarding_api.dart';
import 'package:zangar_business/onboarding/onboarding_flow.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/home_shell.dart';
import 'package:zangar_business/ui/payments_screen.dart';

import 'order_fixtures.dart';
import 'service_fixtures.dart';
import 'support/payments_server.dart';
import 'support/shot.dart';

/// Opt-in captures of the states of frames BZ-V3-180 to 191 (see support/shot.dart).
class _NeverLists extends FakeApi {
  _NeverLists() : super([]);
  @override
  Future<List<Order>> list() => Completer<List<Order>>().future;
}

void main() {
  Widget shell(FakeApi api) => HomeShell(api: api, services: FakeServices(), onSignOut: () {}, autoRefreshInterval: const Duration(hours: 1));

  Future<void> tap(WidgetTester t, String key) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  Future<void> Function(WidgetTester) open(List<String> keys) => (t) async {
    await t.pumpAndSettle();
    for (final key in keys) {
      await tap(t, key);
    }
  };

  void shot(String name, Widget Function() screen, [Future<void> Function(WidgetTester)? settle]) {
    testWidgets('capture $name', skip: !shotsEnabled, (t) async {
      await captureScreen(t, name, screen(), logical: const Size(390, 844), settle: settle);
      await t.pumpWidget(const SizedBox());
    });
  }

  shot('180-all-done', () => shell(FakeApi([])));
  shot('181-queue-empty', () => shell(FakeApi([])), open(['tab-queue']));
  shot('182-no-results', () => shell(FakeApi([order(OrderStatus.pending)])), open(['tab-queue', 'orders-filter-cancelled']));
  shot('183-team-empty', () => shell(FakeApi([], team: const [])), open(['tab-team']));
  shot('184-loading', () => shell(_NeverLists()), (t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  });
  shot('185-load-error', () => shell(FakeApi([])..listError = const OrdersApiException(502, 'http_502')), open(['tab-queue']));
  shot('186-offline', () => shell(FakeApi([])..listError = TimeoutException('slow')), open(['tab-queue']));
  late FakeApi kept;
  shot('187-offline-kept', () => shell(kept = FakeApi([order(OrderStatus.assigned, sp: 'sp1')])), (t) async {
    await open(['tab-queue'])(t);
    kept.listError = TimeoutException('slow');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
  });
  shot('188-no-access', () => PaymentsScreen(api: (PaymentsServer()..forbidden = true).api));
  shot('189-not-linked', () => shell(FakeApi([])..listError = const OrdersApiException(403, 'not_a_partner')), open(['tab-queue']));
  shot(
    '190-conflict',
    () => shell(FakeApi([order(OrderStatus.pending)])..stale = true),
    open(['tab-queue', 'order-o1', 'incoming-details', 'action-confirm', 'accept-without']),
  );
  shot(
    '191-company-failed',
    () => OnboardingFlow(
      api: OnboardingApi(
        baseUrl: 'https://example.invalid',
        send: (build) async => http.Response.fromStream(await MockClient((_) async => throw http.ClientException('offline')).send(build())),
      ),
      onSignOut: () async {},
      cabinet: (_) => const SizedBox(),
    ),
  );
}
