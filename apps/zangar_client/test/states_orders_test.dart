import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/orders/orders_models.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'orders_test.dart' show openHistory, reveal, tapKey;

/// Data-state coverage for lib/orders: loading, empty, error + Retry, offline, success.
class _Api extends FakeOrdersApi {
  _Api([super.orders]);
  Object? estimateError;
  Object? moreError;

  @override
  Future<OrdersPage> orders({required OrdersTab tab, String? q, String? cursor, int limit = 20, required String lang}) async {
    if (cursor != null && moreError != null) throw moreError!;
    return super.orders(tab: tab, q: q, cursor: cursor, limit: limit, lang: lang);
  }

  @override
  Future<EstimateDocumentData> estimateDocument(String id, {required String lang}) async {
    if (estimateError != null) throw estimateError!;
    return super.estimateDocument(id, lang: lang);
  }
}

Future<_Api> _open(WidgetTester t, List<FakeOrder> orders, {String lang = 'ru'}) async {
  final api = _Api(orders);
  await signedIn(t, FakeBackend(services: [electrician]), openServices: false, orders: api);
  if (lang != 'ru') {
    t.platformDispatcher.localesTestValue = [Locale(lang)];
    await t.pumpAndSettle();
  }
  await t.tap(find.byKey(const Key('tab-requests')));
  await pause(t);
  return api;
}

void main() {
  group('orders list states', () {
    testWidgets('offline (SocketException) on first load: designed error, no raw exception, Retry recovers', (t) async {
      final api = _Api([FakeOrder('a1')])..listError = const SocketException('Failed host lookup: api.zangar.test');
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, orders: api);
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);
      expect(find.byKey(const Key('orders-error')), findsOneWidget);
      expect(find.text('Проверьте интернет и повторите.'), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
      expect(find.textContaining('Failed host lookup'), findsNothing);
      expect(find.byKey(const Key('order-card-a1')), findsNothing);
      api.listError = null;
      await t.tap(find.text('Повторить'));
      await pause(t);
      expect(find.byKey(const Key('orders-error')), findsNothing);
      expect(find.byKey(const Key('order-card-a1')), findsOneWidget);
    });

    testWidgets('error text is localized in Kazakh and English', (t) async {
      for (final (lang, title, retry) in [('kk', 'Тапсырыстарды жүктеу мүмкін болмады', 'Қайталау'), ('en', 'Could not load orders', 'Try again')]) {
        final a = _Api([FakeOrder('a1')])..listError = StateError('boom');
        await t.pumpWidget(const SizedBox());
        await signedIn(t, FakeBackend(services: [electrician]), openServices: false, orders: a);
        t.platformDispatcher.localesTestValue = [Locale(lang)];
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('tab-requests')));
        await pause(t);
        expect(find.text(title), findsOneWidget, reason: lang);
        expect(find.text(retry), findsOneWidget, reason: lang);
        expect(find.textContaining('boom'), findsNothing);
      }
    });

    testWidgets('an error on another tab is shown there with Retry; the first tab keeps its list', (t) async {
      final api = await _open(t, [FakeOrder('a1'), completedOrder('c1')]);
      api.listError = StateError('offline');
      await t.tap(find.byKey(const Key('orders-tab-completed')));
      await pause(t);
      expect(find.byKey(const Key('orders-error')), findsOneWidget);
      api.listError = null;
      await t.tap(find.text('Повторить'));
      await pause(t);
      expect(find.byKey(const Key('order-card-c1')), findsOneWidget);
      await t.tap(find.byKey(const Key('orders-tab-active')));
      await pause(t);
      expect(find.byKey(const Key('order-card-a1')), findsOneWidget);
    });

    testWidgets('each empty tab is honest: no cards, no badge, no invented rows', (t) async {
      await _open(t, []);
      expect(find.byKey(const Key('orders-empty')), findsOneWidget);
      expect(find.bySemanticsLabel('Активные'), findsOneWidget);
      for (final (k, text) in [('orders-tab-completed', 'Выполненных заказов пока нет'), ('orders-tab-cancelled', 'Отменённых заказов нет')]) {
        await tapKey(t, k);
        expect(find.byKey(const Key('orders-empty')), findsOneWidget, reason: k);
        expect(find.textContaining('ZG-'), findsNothing, reason: k);
        expect(find.text(text), findsOneWidget, reason: k);
      }
    });

    testWidgets('loading more fails: the loaded cards stay, a retry row loads the next page', (t) async {
      final orders = [for (var i = 0; i < 25; i++) FakeOrder('p${i.toString().padLeft(2, '0')}')];
      final api = await _open(t, orders);
      api.moreError = const SocketException('offline');
      await t.drag(find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first, const Offset(0, -6000));
      await pause(t);
      await reveal(t, 'orders-more-retry');
      expect(find.byKey(const Key('orders-more-retry')), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
      expect(find.byKey(const Key('order-card-p19')), findsOneWidget);
      api.moreError = null;
      await tapKey(t, 'orders-more-retry');
      expect(find.byKey(const Key('orders-more-retry')), findsNothing);
      await reveal(t, 'order-card-p24');
      expect(find.byKey(const Key('order-card-p24')), findsOneWidget);
    });

    testWidgets('a failed background refresh keeps the last good list (no blank page)', (t) async {
      final api = await _open(t, [FakeOrder('a1')]);
      api.listError = StateError('offline');
      await t.fling(find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first, const Offset(0, 500), 1000);
      await pause(t);
      expect(find.byKey(const Key('order-card-a1')), findsOneWidget);
      expect(find.byKey(const Key('orders-error')), findsNothing);
    });
  });

  group('order history and documents states', () {
    testWidgets('history: offline error is a designed state and Retry recovers', (t) async {
      final api = await _open(t, [FakeOrder('h1', master: 'Ерлан С.')]);
      api.detailError = const SocketException('offline');
      await openHistory(t, 'h1');
      expect(find.byKey(const Key('history-error')), findsOneWidget);
      expect(find.text('Не удалось загрузить заказ'), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
      api.detailError = null;
      await tapKey(t, 'history-retry');
      expect(find.byKey(const Key('history-error')), findsNothing);
      expect(find.byKey(const Key('history-service-card')), findsOneWidget);
    });

    testWidgets('estimate document: a load failure is a designed state and Retry recovers', (t) async {
      final line = [const EstimateLineData(id: 'l1', title: 'Диагностика', amount: 3000, status: 'proposed', note: null, extra: false)];
      final api = await _open(t, [FakeOrder('e1', status: orderStatus('arrived'), master: 'Ерлан С.', estimateLines: line)]);
      api.estimateError = const SocketException('offline');
      await openHistory(t, 'e1');
      await tapKey(t, 'history-estimate');
      expect(find.byKey(const Key('estimate-screen')), findsOneWidget);
      expect(find.text('Повторить'), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
      expect(find.byKey(const Key('estimate-list')), findsNothing);
      api.estimateError = null;
      await t.tap(find.text('Повторить'));
      await pause(t);
      expect(find.byKey(const Key('estimate-list')), findsOneWidget);
      expect(find.text('Диагностика'), findsOneWidget);
    });

    testWidgets('review screen: a load failure shows Retry; it then renders the form', (t) async {
      final api = await _open(t, [completedOrder('v1')]);
      await tapKey(t, 'orders-tab-completed');
      api.detailError = const SocketException('offline');
      await tapKey(t, 'order-rate-v1');
      expect(find.byKey(const Key('review-screen')), findsOneWidget);
      expect(find.text('Повторить'), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
      api.detailError = null;
      await t.tap(find.text('Повторить'));
      await pause(t);
      expect(find.text('Повторить'), findsNothing);
      expect(find.byKey(const Key('review-screen')), findsOneWidget);
    });
  });
}
