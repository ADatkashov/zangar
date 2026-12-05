import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/booking/http_backend.dart' show BookingApiException;
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/booking/repository.dart';
import 'package:zangar_client/ui/strings_booking.dart' show formatPrice;

import 'support.dart';

/// Test double for the (not yet existing) booking contract. It lives in tests only and is never wired into the app.
class FakeBackend implements ServiceCatalog, BookingApi {
  FakeBackend({this.services = const [], this.listError, this.slotError});

  List<ServiceOffer> services;
  Object? listError;
  Object? slotError;
  Completer<List<ServiceOffer>>? listGate;
  Set<String> busy = {'11:00', '12:00'};
  Object? submitError;
  Completer<BookingRequest>? submitGate;
  int submits = 0;
  BookingStatus serverStatus = BookingStatus.pending;
  bool refreshFails = false;
  BookingRequest? last;

  @override
  Future<List<ServiceOffer>> listServices() {
    if (listGate != null) return listGate!.future;
    if (listError != null) return Future.error(listError!);
    return Future.value(services);
  }

  @override
  Future<List<TimeSlot>> slots(String serviceId, DateTime day) async {
    if (slotError != null) throw slotError!;
    return [
      for (final h in [9, 10, 11, 12, 14, 15])
        TimeSlot(DateTime(day.year, day.month, day.day, h), available: !busy.contains('${h.toString().padLeft(2, '0')}:00')),
    ];
  }

  @override
  Future<BookingRequest> submit(BookingDraft d) async {
    submits++;
    if (submitGate != null) return submitGate!.future;
    if (submitError != null) throw submitError!;
    return last = BookingRequest(id: 'r1', draft: d, status: BookingStatus.pending);
  }

  @override
  Future<BookingRequest> refresh(String id) async {
    if (refreshFails) throw StateError('offline');
    return BookingRequest(id: id, draft: last!.draft, status: serverStatus);
  }

  @override
  Future<List<BookingRequest>> mine() async => last == null ? [] : [last!];

  List<PriceProposal> priceList = [];
  Object? decideError;
  final decisions = <String>[];

  @override
  Future<List<PriceProposal>> prices(String id) async => List.of(priceList);

  @override
  Future<PriceProposal> decidePrice(String id, String priceId, {required bool approve}) async {
    decisions.add('${approve ? 'approve' : 'reject'}:$priceId');
    if (decideError != null) throw decideError!;
    final i = priceList.indexWhere((p) => p.id == priceId);
    final o = priceList[i];
    return priceList[i] = PriceProposal(id: o.id, kind: o.kind, title: o.title, amountTenge: o.amountTenge, status: approve ? PriceStatus.approved : PriceStatus.rejected);
  }
}

const electrician = ServiceOffer(
  id: 'el',
  title: 'Электрик',
  summary: 'Розетки, люстры, проводка',
  priceFromTenge: 8000,
  masterName: 'Ерлан Сейтов',
  rating: 4.9,
  reviews: 128,
  included: ['Замена розеток', 'Установка светильников'],
  hours: 'Пн–Сб 09:00–20:00',
);

final fixedNow = DateTime(2026, 12, 3, 8);

Future<Harness> signedIn(WidgetTester t, FakeBackend? b,
    {Size size = const Size(400, 800), double textScale = 1, Widget Function(Widget)? wrap, Future<void> Function()? beforeSignIn}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final h = Harness();
  final app = b == null
      ? ZangarApp(controller: h.controller, now: () => fixedNow)
      : ZangarApp(controller: h.controller, catalog: b, api: b, now: () => fixedNow);
  await t.pumpWidget(wrap == null ? app : wrap(app));
  await h.controller.bootstrap();
  await t.pumpAndSettle();
  await beforeSignIn?.call();
  await nativeSignIn(t);
  return h;
}

Future<void> pause(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('real wiring: no booking API -> honest "not connected" state, no invented services', (t) async {
    await signedIn(t, null);
    expect(find.byKey(const Key('not-connected')), findsOneWidget);
    expect(find.text('Каталог услуг пока не подключён'), findsOneWidget);
    expect(find.text('Электрик'), findsNothing);
  });

  testWidgets('loading shows skeleton rows, then the list', (t) async {
    final b = FakeBackend(services: [electrician])..listGate = Completer();
    await signedIn(t, b);
    expect(find.byKey(const Key('loading')), findsOneWidget);
    b.listGate!.complete([electrician]);
    await pause(t);
    expect(find.byKey(const Key('loading')), findsNothing);
    expect(find.text('Электрик'), findsOneWidget);
  });

  testWidgets('empty list and error with retry', (t) async {
    final b = FakeBackend(services: []);
    await signedIn(t, b);
    expect(find.byKey(const Key('empty')), findsOneWidget);
    expect(find.text('Пока нет услуг в вашем районе'), findsOneWidget);

    b.listError = StateError('offline');
    await t.tap(find.text('Обновить'));
    await pause(t);
    expect(find.byKey(const Key('load-error')), findsOneWidget);

    b.listError = null;
    b.services = [electrician];
    await t.tap(find.text('Повторить'));
    await pause(t);
    expect(find.text('Электрик'), findsOneWidget);
  });

  testWidgets('full booking: service -> busy slot cannot be chosen -> address required -> review -> pending, never confirmed locally', (t) async {
    final b = FakeBackend(services: [electrician]);
    await signedIn(t, b);

    await t.tap(find.byKey(const Key('service-el')));
    await pause(t);
    expect(find.byKey(const Key('service-title')), findsOneWidget);
    expect(find.textContaining('8'), findsWidgets);
    await t.tap(find.byKey(const Key('pick-date')));
    await pause(t);

    // unavailable slots are visible, marked "Занято", and not selectable
    expect(find.text('Занято'), findsNWidgets(2));
    expect(tester(t, const Key('check-request')).onPressed, isNull);
    await t.tap(find.byKey(const Key('slot-11:00')));
    await t.pump();
    expect(tester(t, const Key('check-request')).onPressed, isNull);

    await t.tap(find.byKey(const Key('slot-14:00')));
    await t.pump();
    expect(tester(t, const Key('check-request')).onPressed, isNotNull);

    // street is required
    await t.tap(find.byKey(const Key('check-request')));
    await t.pump();
    expect(find.text('Укажите улицу и дом'), findsOneWidget);

    await t.enterText(find.byKey(const Key('street')), 'ул. Достык 89');
    await t.enterText(find.byKey(const Key('apartment')), '12');
    await t.enterText(find.byKey(const Key('note')), 'Не работает розетка');
    await t.tap(find.byKey(const Key('check-request')));
    await pause(t);

    expect(find.text('Проверьте заявку'), findsOneWidget);
    expect(find.text('ул. Достык 89, кв. 12, Алматы'), findsOneWidget);
    expect(find.text('14:00'), findsOneWidget);
    expect(find.text('Мастер должен подтвердить заявку. Оплата не требуется.'), findsOneWidget);
    expect(b.submits, 0);

    await t.tap(find.byKey(const Key('send')));
    await pause(t);
    expect(b.submits, 1);
    expect(find.byKey(const Key('status-title')), findsOneWidget);
    expect(find.text('Заявка отправлена'), findsOneWidget);
    expect(find.text('Ожидает подтверждения'), findsWidgets);
    expect(find.text('Подтверждена'), findsOneWidget); // only the greyed upcoming step, not a status chip
    expect(find.text('Заявка подтверждена'), findsNothing);

    // the server (partner) confirms -> only then the client shows it
    b.serverStatus = BookingStatus.confirmed;
    await t.tap(find.byKey(const Key('check-status')));
    await pause(t);
    expect(find.text('Заявка подтверждена'), findsOneWidget);
    expect(find.textContaining('Ерлан Сейтов подтвердил визит'), findsOneWidget);

    // refresh failure keeps the last known status
    b.refreshFails = true;
    await t.tap(find.byKey(const Key('check-status')));
    await pause(t);
    expect(find.byKey(const Key('status-refresh-failed')), findsOneWidget);
    expect(find.text('Заявка подтверждена'), findsOneWidget);

    // declined by the partner
    b
      ..refreshFails = false
      ..serverStatus = BookingStatus.declined;
    await t.tap(find.byKey(const Key('check-status')));
    await pause(t);
    expect(find.text('Мастер не смог принять заявку'), findsOneWidget);
  });

  testWidgets('submit: double tap sends once; slot taken and network failure show messages and allow retry', (t) async {
    final b = FakeBackend(services: [electrician]);
    await signedIn(t, b);
    await t.tap(find.byKey(const Key('service-el')));
    await pause(t);
    await t.tap(find.byKey(const Key('pick-date')));
    await pause(t);
    await t.tap(find.byKey(const Key('slot-15:00')));
    await t.enterText(find.byKey(const Key('street')), 'ул. Абая 1');
    await t.pump();
    await t.tap(find.byKey(const Key('check-request')));
    await pause(t);

    b.submitGate = Completer();
    await t.tap(find.byKey(const Key('send')));
    await t.pump();
    await t.tap(find.byKey(const Key('send')), warnIfMissed: false);
    await t.pump();
    expect(b.submits, 1);
    b.submitGate!.completeError(const SlotTaken());
    await pause(t);
    expect(find.text('Это время только что заняли. Выберите другое.'), findsOneWidget);

    b
      ..submitGate = null
      ..submitError = StateError('offline');
    await t.tap(find.byKey(const Key('send')));
    await pause(t);
    expect(find.byKey(const Key('send-error')), findsOneWidget);
    expect(b.submits, 2);

    b.submitError = null;
    await t.tap(find.byKey(const Key('send')));
    await pause(t);
    expect(find.text('Заявка отправлена'), findsOneWidget);
    expect(b.submits, 3);
  });

  testWidgets('slots error and requests tab states', (t) async {
    final b = FakeBackend(services: [electrician])..slotError = StateError('offline');
    await signedIn(t, b);
    await t.tap(find.byKey(const Key('service-el')));
    await pause(t);
    await t.tap(find.byKey(const Key('pick-date')));
    await pause(t);
    expect(find.byKey(const Key('slots-error')), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await pause(t);
    await t.tap(find.byType(BackButton));
    await pause(t);
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    expect(find.text('Заявок пока нет'), findsOneWidget);
  });

  testWidgets('dark mode: system dark brightness uses the dark design tokens and the flow does not overflow', (t) async {
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    final b = FakeBackend(services: [electrician]);
    await signedIn(t, b);
    final scaffold = t.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor ?? Theme.of(t.element(find.byType(Scaffold).first)).scaffoldBackgroundColor, const Color(0xFF0D0E13));
    expect(Theme.of(t.element(find.byType(Scaffold).first)).brightness, Brightness.dark);
    await t.ensureVisible(find.byKey(const Key('service-el')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('service-el')));
    await pause(t);
    expect(t.takeException(), isNull);
  });

  testWidgets('compact screen with 200% text: schedule and review do not overflow', (t) async {
    final b = FakeBackend(services: [electrician]);
    await signedIn(t, b, size: const Size(320, 568), textScale: 2.0);
    await t.ensureVisible(find.byKey(const Key('service-el')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('service-el')));
    await pause(t);
    await t.tap(find.byKey(const Key('pick-date')));
    await pause(t);
    expect(t.takeException(), isNull);
    for (final k in ['slot-14:00']) {
      await t.ensureVisible(find.byKey(Key(k)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(k)));
    }
    await t.ensureVisible(find.byKey(const Key('street')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('street')), 'ул. Достык 89');
    await t.pump();
    await t.tap(find.byKey(const Key('check-request')));
    await pause(t);
    expect(t.takeException(), isNull);
  });

  /// Scrolls the status list so the price card is above the bottom bar.
  Future<void> showPrice(WidgetTester t) async {
    await t.drag(find.byType(ListView).first, const Offset(0, -400));
    await t.pumpAndSettle();
  }

  Future<FakeBackend> arrivedWithPrice(WidgetTester t, {Size size = const Size(400, 800), double textScale = 1}) async {
    final b = FakeBackend(services: [electrician]);
    await signedIn(t, b, size: size, textScale: textScale);
    Future<void> tapKey(String k) async {
      await t.ensureVisible(find.byKey(Key(k)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(k)));
    }

    await tapKey('service-el');
    await pause(t);
    await tapKey('pick-date');
    await pause(t);
    await tapKey('slot-14:00');
    await t.ensureVisible(find.byKey(const Key('street')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('street')), 'ул. Абая 1');
    await t.pump();
    await tapKey('check-request');
    await pause(t);
    await tapKey('send');
    await pause(t);
    b
      ..serverStatus = BookingStatus.arrived
      ..priceList = [const PriceProposal(id: 'p1', kind: PriceKind.extra, title: 'Новый кабель', amountTenge: 12500, status: PriceStatus.proposed)];
    await t.tap(find.byKey(const Key('check-status')));
    await pause(t);
    return b;
  }

  testWidgets('price: the proposed price is shown with Approve and Reject; approving sends the decision and shows the server answer', (t) async {
    final b = await arrivedWithPrice(t);
    expect(find.byKey(const Key('price-needs-decision')), findsOneWidget);
    await showPrice(t);
    expect(find.text(formatPrice(12500)), findsOneWidget);
    await showPrice(t);
    await t.tap(find.byKey(const Key('price-approve-p1')));
    await pause(t);
    expect(b.decisions, ['approve:p1']);
    expect(find.text('Вы согласились'), findsOneWidget);
    expect(find.byKey(const Key('price-approve-p1')), findsNothing);
  });

  testWidgets('price: reject asks for confirmation first; Back sends nothing', (t) async {
    final b = await arrivedWithPrice(t);
    await showPrice(t);
    await t.tap(find.byKey(const Key('price-reject-p1')));
    await t.pumpAndSettle();
    await t.tap(find.text('Назад'));
    await t.pumpAndSettle();
    expect(b.decisions, isEmpty);
    await t.tap(find.byKey(const Key('price-reject-p1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('price-reject-confirm')));
    await pause(t);
    expect(b.decisions, ['reject:p1']);
    expect(find.text('Вы отклонили'), findsOneWidget);
  });

  testWidgets('price: a stale or failed decision shows a message and reloads the truth', (t) async {
    final b = await arrivedWithPrice(t);
    b.decideError = const BookingApiException(409, 'invalid_state');
    b.priceList = [const PriceProposal(id: 'p1', kind: PriceKind.extra, title: 'Новый кабель', amountTenge: 12500, status: PriceStatus.withdrawn)];
    await showPrice(t);
    // the screen still shows the old list until reload; the tap hits the server and the screen reloads the truth
    await t.tap(find.byKey(const Key('price-approve-p1')));
    await pause(t);
    expect(find.text('Цена уже изменилась. Мы обновили данные.'), findsOneWidget);
    expect(find.text('Мастер отозвал'), findsOneWidget);
    expect(find.byKey(const Key('price-approve-p1')), findsNothing);
  });

  testWidgets('price: 320dp at 200% text does not overflow', (t) async {
    await arrivedWithPrice(t, size: const Size(320, 568), textScale: 2);
    expect(t.takeException(), isNull);
  });
}

FilledButton tester(WidgetTester t, Key k) => t.widget<FilledButton>(find.byKey(k));
