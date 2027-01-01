import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/ui/client_theme.dart';
import 'package:zangar_client/booking/http_backend.dart' show BookingApiException;
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/disputes/threads_api.dart';
import 'package:zangar_client/orders/orders_widgets.dart' show GradientPill;
import 'package:zangar_client/payments/payment_history_screen.dart';
import 'package:zangar_client/payments/payment_methods_screen.dart';
import 'package:zangar_client/payments/payment_screen.dart';
import 'package:zangar_client/payments/payments_api.dart';
import 'package:zangar_client/security/security_api.dart';
import 'package:zangar_client/security/security_screen.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;
import 'orders_fakes.dart';
import 'orders_test.dart' show tapKey;
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import 'security_test.dart' show FakePasskeys, FakeSecurityApi;
import 'threads_test.dart' show FakeThreadsApi;
import 'support/fake_direct_payments.dart';

/// Data-state coverage for lib/payments, lib/security and lib/disputes: loading, empty, error + Retry, offline, success.
const _offline = SocketException('Failed host lookup: api.zangar.test');

PaymentIntent _intent(String id, String status) => PaymentIntent(id: id, orderId: 'o1', orderNumber: 'Z-100043', status: status, amountTenge: 15000, refundedTenge: 0, provider: 'mock', currency: 'KZT', createdAt: '2026-12-12T10:00:00+05:00', mode: 'online');

class _Payments with OnlineModePayments implements PaymentsApi {
  Object? error; // thrown by every read while set
  Object? deleteError;
  Completer<void>? gate;
  List<PaymentMethod> methodList = [const PaymentMethod(id: 'm1', provider: 'mock', brand: 'Kaspi.kz', last4: '4587', isDefault: true)];
  List<PaymentIntent> history = [];
  int reads = 0;

  Future<void> _read() async {
    reads++;
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
  }

  @override
  Future<List<PaymentIntent>> payments() async {
    await _read();
    return history;
  }

  @override
  Future<List<PaymentMethod>> methods() async {
    await _read();
    return List.of(methodList);
  }

  @override
  Future<PaymentIntent?> orderPayment(String orderId) async {
    await _read();
    return null;
  }

  @override
  Future<void> deleteMethod(String methodId) async {
    if (deleteError != null) throw deleteError!;
    methodList.removeWhere((m) => m.id == methodId);
  }

  @override
  Future<PaymentIntent> createIntent(String orderId, String idempotencyKey) async => throw _offline;

  @override
  Future<PaymentIntent> confirm(String intentId, String? methodId) async => throw _offline;

  @override
  Future<PaymentIntent> cancel(String intentId) async => throw _offline;

  @override
  Future<PaymentMethod> createMethod(String brand, String last4) async => throw _offline;
}

Future<void> _pump(WidgetTester t, Widget home, {String lang = 'ru', Passkeys? passkeys}) async {
  t.view.physicalSize = const Size(800, 1800);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: clientTheme(Brightness.light),
    locale: Locale(lang),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: passkeys == null ? null : (context, child) => PasskeyScope(passkeys: passkeys, child: child!),
    home: home,
  ));
}

void main() {
  group('payment history', () {
    testWidgets('loading, then empty: honest line, no rows', (t) async {
      final api = _Payments()..gate = Completer();
      await _pump(t, PaymentHistoryScreen(api: api));
      await t.pump();
      expect(find.byKey(const Key('payments-loading')), findsOneWidget);
      api.gate!.complete();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('payments-loading')), findsNothing);
      expect(find.byKey(const Key('payments-empty')), findsOneWidget);
      expect(find.text('Платежей пока нет'), findsOneWidget);
      expect(find.textContaining('Z-'), findsNothing);
    });

    testWidgets('offline: designed error without the raw exception; Retry reloads and recovers', (t) async {
      final api = _Payments()
        ..error = _offline
        ..history = [_intent('p1', 'succeeded')];
      await _pump(t, PaymentHistoryScreen(api: api));
      await t.pumpAndSettle();
      expect(find.text('Не удалось загрузить заказы'), findsNothing); // must not say "orders" on the payments screen
      expect(find.textContaining('платёжные данные'), findsOneWidget);
      expect(find.byKey(const Key('payments-retry')), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
      expect(find.textContaining('Failed host'), findsNothing);
      api.error = null;
      await t.tap(find.byKey(const Key('payments-retry')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('payments-retry')), findsNothing);
      expect(find.textContaining('Z-100043'), findsOneWidget);
    });

    for (final (lang, retry, msg) in [('kk', 'Қайталау', 'Төлем деректері жүктелмеді'), ('en', 'Try again', 'Could not load payment data')]) {
      testWidgets('error state is localized ($lang)', (t) async {
        await _pump(t, PaymentHistoryScreen(api: _Payments()..error = StateError('boom')), lang: lang);
        await t.pumpAndSettle();
        expect(find.text(retry), findsOneWidget);
        expect(find.textContaining(msg), findsOneWidget);
        expect(find.textContaining('boom'), findsNothing);
        expect(find.textContaining('StateError'), findsNothing);
      });
    }
  });

  group('payment methods', () {
    testWidgets('loading, then success; empty list says so and invents nothing', (t) async {
      final api = _Payments()..gate = Completer();
      await _pump(t, PaymentMethodsScreen(api: api));
      await t.pump();
      expect(find.byKey(const Key('methods-loading')), findsOneWidget);
      api.gate!.complete();
      await t.pumpAndSettle();
      expect(find.textContaining('4587'), findsOneWidget);
      expect(find.byKey(const Key('methods-empty')), findsNothing);

      await t.pumpWidget(const SizedBox());
      await _pump(t, PaymentMethodsScreen(api: _Payments()..methodList = []));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('methods-empty')), findsOneWidget);
      expect(find.text('Нет сохранённых способов оплаты'), findsOneWidget);
      expect(find.textContaining('Kaspi'), findsNothing);
    });

    testWidgets('offline: error with Retry that recovers', (t) async {
      final api = _Payments()..error = _offline;
      await _pump(t, PaymentMethodsScreen(api: api));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('methods-retry')), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
      api.error = null;
      await t.tap(find.byKey(const Key('methods-retry')));
      await t.pumpAndSettle();
      expect(find.textContaining('4587'), findsOneWidget);
    });

    testWidgets('a delete that fails is reported (not silent) and the method stays', (t) async {
      final api = _Payments()..deleteError = _offline;
      await _pump(t, PaymentMethodsScreen(api: api));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('method-delete-m1')));
      await t.pumpAndSettle();
      expect(find.textContaining('Не удалось выполнить оплату'), findsOneWidget);
      expect(find.textContaining('4587'), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
    });
  });

  group('pay screen', () {
    testWidgets('loading, offline error with Retry, then the breakdown', (t) async {
      final api = _Payments()
        ..gate = Completer()
        ..error = _offline;
      await _pump(t, PaymentScreen(api: api, orderId: 'o1', orderNumber: 'Z-100043', amountTenge: 15000));
      await t.pump();
      expect(find.byKey(const Key('pay-loading')), findsOneWidget);
      api.gate!.complete();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('pay-retry-load')), findsOneWidget);
      expect(find.byKey(const Key('pay-confirm')), findsNothing);
      expect(find.textContaining('SocketException'), findsNothing);
      api.error = null;
      api.gate = null;
      await t.tap(find.byKey(const Key('pay-retry-load')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('pay-retry-load')), findsNothing);
      expect(find.byKey(const Key('pay-confirm')), findsOneWidget);
    });

    testWidgets('no saved methods: honest line, the pay button cannot be pressed', (t) async {
      await _pump(t, PaymentScreen(api: _Payments()..methodList = [], orderId: 'o1', orderNumber: 'Z-100043', amountTenge: 15000));
      await t.pumpAndSettle();
      expect(find.text('Нет сохранённых способов оплаты'), findsOneWidget);
      expect(t.widget<GradientPill>(find.byKey(const Key('pay-confirm'))).onPressed, isNull);
    });

    testWidgets('a payment that fails offline shows the localized action error, not the exception', (t) async {
      await _pump(t, PaymentScreen(api: _Payments(), orderId: 'o1', orderNumber: 'Z-100043', amountTenge: 15000));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('pay-confirm')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('pay-action-error')), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
      expect(find.byKey(const Key('pay-success')), findsNothing);
    });
  });

  group('security states', () {
    Future<void> pumpSecurity(WidgetTester t, SecurityApi api, SecuritySection section, {String lang = 'ru'}) =>
        _pump(t, SecurityScreen(api: api, section: section), lang: lang, passkeys: FakePasskeys(api as FakeSecurityApi));

    testWidgets('loading shows the spinner, then success', (t) async {
      final api = _SlowSecurity()..gate = Completer();
      await pumpSecurity(t, api, SecuritySection.devices);
      await t.pump();
      expect(find.byKey(const Key('security-loading')), findsOneWidget);
      api.gate!.complete();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('security-loading')), findsNothing);
      expect(find.text('Android · сейчас'), findsOneWidget);
    });

    testWidgets('empty: no sessions and no passkeys are said so, nothing invented', (t) async {
      await pumpSecurity(t, FakeSecurityApi(), SecuritySection.devices);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('security-no-sessions')), findsOneWidget);
      expect(find.byKey(const Key('security-terminate-others')), findsNothing);
      await t.pumpWidget(const SizedBox());
      await pumpSecurity(t, FakeSecurityApi(), SecuritySection.passkeys);
      await t.pumpAndSettle();
      expect(find.text('Passkey не настроены'), findsOneWidget);
    });

    testWidgets('offline error with Retry recovers on every page', (t) async {
      for (final section in [SecuritySection.devices, SecuritySection.signIn, SecuritySection.passkeys]) {
        final api = FakeSecurityApi()
          ..loadError = _offline
          ..sessionList = [securityCurrent];
        await t.pumpWidget(const SizedBox());
        await pumpSecurity(t, api, section);
        await t.pumpAndSettle();
        expect(find.byKey(const Key('security-error')), findsOneWidget, reason: '$section');
        expect(find.textContaining('SocketException'), findsNothing);
        api.loadError = null;
        await t.tap(find.byKey(const Key('security-retry')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('security-error')), findsNothing, reason: '$section');
      }
    });

    for (final (lang, retry) in [('kk', 'Қайталау'), ('en', 'Try again')]) {
      testWidgets('error and unavailable states are localized ($lang)', (t) async {
        await pumpSecurity(t, FakeSecurityApi()..loadError = StateError('boom'), SecuritySection.devices, lang: lang);
        await t.pumpAndSettle();
        expect(find.byKey(const Key('security-error')), findsOneWidget);
        expect(find.text(retry), findsOneWidget);
        expect(find.textContaining('boom'), findsNothing);
        await t.pumpWidget(const SizedBox());
        await pumpSecurity(t, FakeSecurityApi()..unavailable = true, SecuritySection.devices, lang: lang);
        await t.pumpAndSettle();
        expect(find.byKey(const Key('security-unavailable')), findsOneWidget);
        expect(find.text(retry), findsNothing); // an unprovisioned seam offers no pointless retry
      });
    }

    testWidgets('a terminate that fails offline says so and the list is reloaded', (t) async {
      final api = _FailingTerminate()..sessionList = [securityCurrent, securityOther];
      await pumpSecurity(t, api, SecuritySection.devices);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('security-terminate-others')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('security-confirm')));
      await t.pumpAndSettle();
      expect(find.textContaining('SocketException'), findsNothing);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('ZANGAR · 5.6.7.8'), findsOneWidget);
    });
  });

  group('dispute and support threads', () {
    const ref = DisputeThreadRef('f2', 'd1');

    Future<FakeThreadsApi> openDispute(WidgetTester t, FakeThreadsApi threads, {String lang = 'ru'}) async {
      final backend = FakeBackend(services: [electrician])..disputeList.add(const Dispute(id: 'd1', reason: DisputeReason.quality, description: 'Протекает', status: DisputeStatus.open));
      await signedIn(t, backend, openServices: false, orders: FakeOrdersApi([completedOrder('f2')..disputeOpen = true]), threads: threads, size: const Size(400, 1200));
      if (lang != 'ru') {
        t.platformDispatcher.localesTestValue = [Locale(lang)];
        await t.pumpAndSettle();
      }
      await t.tap(find.byKey(const Key('tab-requests')));
      await pause(t);
      await tapKey(t, 'orders-tab-completed');
      await tapKey(t, 'order-card-f2');
      await tapKey(t, 'history-dispute-open');
      return threads;
    }

    testWidgets('offline: the thread shows a designed error; Retry reloads and shows the messages', (t) async {
      final threads = FakeThreadsApi()
        ..loadError = _offline
        ..seed(ref, [ThreadMessage(id: 'm1', authorRole: 'control', body: 'Спор принят', photos: const [], createdAt: DateTime(2026, 12, 12, 10))]);
      await openDispute(t, threads);
      expect(find.byKey(const Key('thread-error')), findsOneWidget);
      expect(find.text('Не удалось загрузить переписку'), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
      threads.loadError = null;
      await t.tap(find.byKey(const Key('thread-retry')));
      await pause(t);
      expect(find.byKey(const Key('thread-error')), findsNothing);
      expect(find.text('Спор принят'), findsOneWidget);
    });

    testWidgets('a missing thread (404) is its own state without a Retry', (t) async {
      final threads = FakeThreadsApi()..loadError = const BookingApiException(404, 'not_found');
      await openDispute(t, threads);
      expect(find.byKey(const Key('thread-notfound')), findsOneWidget);
      expect(find.byKey(const Key('thread-retry')), findsNothing);
      expect(find.byKey(const Key('thread-error')), findsNothing);
    });

    testWidgets('a thread with only the description: no "no messages" line under it, no invented control message', (t) async {
      await openDispute(t, FakeThreadsApi());
      expect(find.byKey(const Key('dispute-description')), findsOneWidget);
      expect(find.byKey(const Key('thread-empty')), findsNothing);
      expect(find.text('Поддержка ZANGAR'), findsNothing);
    });

    for (final (lang, text) in [('kk', 'Хат алмасу жүктелмеді'), ('en', 'Could not load the thread')]) {
      testWidgets('thread error is localized ($lang)', (t) async {
        await openDispute(t, FakeThreadsApi()..loadError = StateError('boom'), lang: lang);
        expect(find.text(text), findsOneWidget);
        expect(find.textContaining('boom'), findsNothing);
      });
    }
  });
}

final securityCurrent = SecuritySession(id: '11111111-1111-4111-8111-111111111111', ipAddress: '1.2.3.4', startedAt: DateTime(2026, 12, 12, 10), lastAccessAt: DateTime(2026, 12, 12, 11), clients: const ['zangar-client'], current: true);
final securityOther = SecuritySession(id: '22222222-2222-4222-8222-222222222222', ipAddress: '5.6.7.8', startedAt: DateTime(2026, 12, 11, 10), lastAccessAt: DateTime(2026, 12, 11, 11), clients: const ['zangar-client'], current: false);

class _SlowSecurity extends FakeSecurityApi {
  _SlowSecurity() {
    sessionList = [securityCurrent];
  }
  Completer<void>? gate;

  @override
  Future<List<SecuritySession>> sessions() async {
    if (gate != null) await gate!.future;
    return super.sessions();
  }
}

class _FailingTerminate extends FakeSecurityApi {
  @override
  Future<void> deleteOtherSessions() async => throw _offline;
}
