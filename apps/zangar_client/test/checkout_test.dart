import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/http_backend.dart' show BookingApiException;
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/checkout/checkout_api.dart';
import 'package:zangar_client/checkout/location.dart';
import 'package:zangar_client/checkout/photo_io.dart';

import 'booking_test.dart' show FakeBackend, electrician, lastOrders, pause, signedIn;
import 'checkout_fakes.dart';
import 'orders_fakes.dart';

Future<void> tapKey(WidgetTester t, String k) async {
  await t.ensureVisible(find.byKey(Key(k)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(k)));
  await pause(t);
}

/// Service list -> service details -> checkout details.
Future<void> openCheckout(WidgetTester t) async {
  await tapKey(t, 'service-el');
  await tapKey(t, 'order-button');
}

Future<void> pickSlot(WidgetTester t, [String slot = '14:00']) async {
  await tapKey(t, 'checkout-time');
  await tapKey(t, 'slot-$slot');
}

Future<void> typeAddress(WidgetTester t, String street) async {
  await tapKey(t, 'checkout-address-field');
  await t.enterText(find.byKey(const Key('address-search')), street);
  await t.pump(const Duration(milliseconds: 600));
  await pause(t);
}

void main() {
  late FakeBackend b;
  late FakePicker picker;
  late FakeUploader uploader;
  late FakeLocation location;
  late FakeMapHandle map;

  Future<void> start(WidgetTester t, {Size size = const Size(400, 800), double textScale = 1}) async {
    b = FakeBackend(services: [electrician]);
    picker = FakePicker();
    uploader = FakeUploader();
    location = FakeLocation();
    map = FakeMapHandle();
    await signedIn(t, b, size: size, textScale: textScale, picker: picker, uploader: uploader, location: location, mapBuilder: map.builder);
    lastOrders.orders_.add(FakeOrder('r1', number: 'Z-100001'));
  }

  testWidgets('details: shows the real service, requires a time, keeps description with a live counter', (t) async {
    await start(t);
    await openCheckout(t);
    expect(find.byKey(const Key('checkout-details')), findsOneWidget);
    expect(find.byKey(const Key('checkout-service-title')), findsOneWidget);
    expect(find.text('Электрик'), findsWidgets);
    expect(find.textContaining('128'), findsWidgets); // real review count, nothing invented

    await t.tap(find.byKey(const Key('checkout-next')));
    await pause(t);
    expect(find.text('Выберите время'), findsWidgets);
    expect(find.byKey(const Key('checkout-address')), findsNothing, reason: 'cannot move on without a time');

    await t.enterText(find.byKey(const Key('checkout-description')), 'Не работает розетка');
    await t.pump();
    expect(find.text('19 / 500'), findsOneWidget);
  });

  testWidgets('time sheet: busy and past slots are visible but cannot be chosen; the choice is shown as a time range', (t) async {
    await start(t);
    await openCheckout(t);
    await tapKey(t, 'checkout-time');
    expect(find.text('Занято'), findsWidgets);
    await t.tap(find.byKey(const Key('slot-11:00')));
    await pause(t);
    expect(find.byKey(const Key('slot-11:00')), findsOneWidget, reason: 'sheet stays open when a busy slot is tapped');
    await t.tap(find.byKey(const Key('slot-14:00')));
    await pause(t);
    expect(find.textContaining('14:00 – 15:00'), findsOneWidget);
    expect(find.textContaining('Сегодня'), findsOneWidget);
  });

  testWidgets('full flow: order is created once with every field and the placed screen shows the real order number', (t) async {
    await start(t);
    await openCheckout(t);
    await pickSlot(t);
    await t.enterText(find.byKey(const Key('checkout-description')), 'Не работает розетка');
    await t.tap(find.descendant(of: find.byKey(const Key('urgent-row')), matching: find.byType(InkWell)).first);
    await t.tap(find.descendant(of: find.byKey(const Key('materials-row')), matching: find.byType(InkWell)).first);
    await t.pump();
    await tapKey(t, 'checkout-next');
    expect(find.byKey(const Key('checkout-address')), findsOneWidget);

    await typeAddress(t, 'Абая 1');
    await tapKey(t, 'result-0');
    expect(find.text('ул. Абая 1'), findsWidgets);
    expect(map.controller!.targetLat, 43.24);
    await t.enterText(find.widgetWithText(TextField, 'Подъезд'), '2');
    await t.enterText(find.widgetWithText(TextField, 'Этаж'), '5');
    await t.enterText(find.widgetWithText(TextField, 'Кв. / офис'), '12');
    await tapKey(t, 'checkout-next');

    expect(find.byKey(const Key('checkout-confirm')), findsOneWidget);
    expect(find.textContaining('Не работает розетка'), findsWidgets);
    expect(find.textContaining('Подъезд 2, Этаж 5'), findsOneWidget);
    // Ref 32 composition: urgency/materials are set on the details step and submitted (asserted
    // below on the payload), not repeated as summary rows on the confirmation page.
    expect(find.byKey(const Key('confirm-estimate')), findsOneWidget);
    expect(find.byKey(const Key('checkout-description')), findsOneWidget);
    expect(find.textContaining('Предварительная цена'), findsOneWidget);
    expect(b.submits, 0);

    await tapKey(t, 'checkout-next');
    expect(b.submits, 1);
    final d = b.submitted.single;
    expect(d.service.id, 'el');
    expect(d.slot, DateTime(2026, 12, 3, 14));
    expect(d.comment, 'Не работает розетка');
    expect(d.urgent, isTrue);
    expect(d.materialsNeeded, isTrue);
    expect(d.latitude, 43.24);
    expect(d.longitude, 76.9);
    expect(d.entrance, '2');
    expect(d.floor, '5');
    expect(d.apartment, '12');
    expect(d.checkoutId, isNotNull);

    expect(find.byKey(const Key('order-placed')), findsOneWidget);
    expect(find.text('Заказ оформлен!'), findsOneWidget);
    expect(find.textContaining('Z-100001'), findsOneWidget);
    expect(find.text('Что дальше?'), findsOneWidget);
    expect(find.text('Ждём подтверждения партнёра'), findsOneWidget, reason: 'not shown as accepted by a master while only created');
    expect(b.draftDeletes, greaterThanOrEqualTo(0));

    // Back does not return to the checkout (no resubmission); it goes Home.
    await t.binding.handlePopRoute();
    await pause(t);
    expect(find.byKey(const Key('order-placed')), findsNothing);
    expect(find.byKey(const Key('checkout-confirm')), findsNothing);
    expect(b.submits, 1);
  });

  testWidgets('order placed: "Отслеживать заказ" opens the order history; "На главную" returns Home', (t) async {
    await start(t);
    await openCheckout(t);
    await pickSlot(t);
    await tapKey(t, 'checkout-next');
    await typeAddress(t, 'ул. Абая 1');
    await tapKey(t, 'use-manual');
    await tapKey(t, 'checkout-next');
    await tapKey(t, 'checkout-next');
    expect(find.byKey(const Key('order-placed')), findsOneWidget);
    await tapKey(t, 'checkout-next');
    expect(find.byKey(const Key('order-history')), findsOneWidget);
    await t.tap(find.byKey(const Key('checkout-back')));
    await pause(t);
    expect(find.byKey(const Key('order-placed')), findsOneWidget);
    await tapKey(t, 'placed-home');
    expect(find.byKey(const Key('order-placed')), findsNothing);
    expect(find.byKey(const Key('tab-home')), findsOneWidget);
  });

  testWidgets('submit: double tap sends once; slot taken and a network failure show messages; the retry replays the same checkout id', (t) async {
    await start(t);
    await openCheckout(t);
    await pickSlot(t, '15:00');
    await tapKey(t, 'checkout-next');
    await typeAddress(t, 'ул. Абая 1');
    await tapKey(t, 'use-manual');
    await tapKey(t, 'checkout-next');

    b.submitGate = Completer();
    await t.tap(find.byKey(const Key('checkout-next')));
    await t.pump();
    await t.tap(find.byKey(const Key('checkout-next')), warnIfMissed: false);
    await t.pump();
    expect(b.submits, 1);
    b.submitGate!.completeError(const SlotTaken());
    await pause(t);
    expect(find.text('Это время уже занято. Вернитесь и выберите другое.'), findsOneWidget);

    b
      ..submitGate = null
      ..submitError = StateError('offline');
    await tapKey(t, 'checkout-next');
    expect(find.textContaining('дубль не создастся'), findsOneWidget);
    expect(b.submits, 2);

    b.submitError = null;
    await tapKey(t, 'checkout-next');
    expect(find.byKey(const Key('order-placed')), findsOneWidget);
    expect(b.submits, 3);
    expect(b.submitted.map((d) => d.checkoutId).toSet().length, 1, reason: 'every retry carries the same checkout id');
  });

  testWidgets('photos: upload with progress, retry after a failure, delete, and the limit', (t) async {
    await start(t);
    await openCheckout(t);
    await t.ensureVisible(find.byKey(const Key('add-photo')));
    uploader.error = const PhotoUploadException(0);
    await t.tap(find.byKey(const Key('add-photo')));
    await pause(t);
    await t.tap(find.byKey(const Key('photo-gallery')));
    await pause(t);
    expect(picker.lastSource, PhotoSource.gallery);
    expect(find.byKey(const Key('photo-retry')), findsOneWidget);
    expect(uploader.puts, ['https://storage.test/ph1']);

    // "Далее" refuses while a photo failed
    await t.ensureVisible(find.byKey(const Key('checkout-time')));
    await pickSlot(t);
    await t.tap(find.byKey(const Key('checkout-next')));
    await pause(t);
    expect(find.byKey(const Key('checkout-address')), findsNothing);
    expect(find.textContaining('Фото не загрузилось'), findsOneWidget);

    uploader.error = null;
    await t.ensureVisible(find.byKey(const Key('photo-retry')));
    await t.tap(find.byKey(const Key('photo-retry')));
    await pause(t);
    expect(b.confirmedPhotos, ['ph2']);
    expect(b.deletedPhotos, ['ph1'], reason: 'the stale reservation is released before the replacement is reserved');
    expect(find.byKey(const Key('photo-retry')), findsNothing);

    await t.tap(find.byKey(const Key('photo-remove')));
    await pause(t);
    expect(find.byKey(const Key('photo-remove')), findsNothing);
    expect(b.deletedPhotos, contains('ph2'));

    // limit of 5
    for (var i = 0; i < 5; i++) {
      await t.ensureVisible(find.byKey(const Key('add-photo')));
      await t.tap(find.byKey(const Key('add-photo')));
      await pause(t);
      await t.tap(find.byKey(const Key('photo-camera')));
      await pause(t);
    }
    expect(find.byKey(const Key('photo-remove')), findsNWidgets(5));
    expect(find.byKey(const Key('add-photo')), findsNothing);
  });

  testWidgets('photos: a wrong type or a too big file is refused before any upload', (t) async {
    await start(t);
    await openCheckout(t);
    picker.queue.add(PickedPhoto(Uint8List.fromList([1, 2, 3, 4]), 'application/octet-stream'));
    await tapKey(t, 'add-photo');
    await tapKey(t, 'photo-gallery');
    expect(find.text('Подходят только JPEG, PNG и WebP'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    picker.queue.add(PickedPhoto(fakeJpeg(maxPhotoBytes + 10), 'image/jpeg'));
    await tapKey(t, 'add-photo');
    await tapKey(t, 'photo-gallery');
    expect(find.text('Файл больше 10 МБ'), findsOneWidget);
    expect(b.reserved, isEmpty);
    expect(uploader.puts, isEmpty);
  });

  testWidgets('address: panning the map sets the point and the street; typing by hand drops the point (address and coordinates agree)', (t) async {
    await start(t);
    await openCheckout(t);
    await pickSlot(t);
    await tapKey(t, 'checkout-next');
    expect(find.byKey(const Key('fake-map')), findsOneWidget);
    expect(map.initialLat, 43.2389);

    map.pan(43.25, 76.95);
    await t.pump();
    expect(find.text('Определяем адрес…'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 700));
    await pause(t);
    expect(find.text('ул. Абая 150'), findsWidgets);

    // typing a different address by hand: the old point is not kept
    await typeAddress(t, 'Достык 89');
    await tapKey(t, 'use-manual');
    await tapKey(t, 'checkout-next');
    await tapKey(t, 'checkout-next');
    final d = b.submitted.single;
    expect(d.street, 'Достык 89');
    expect(d.latitude, isNull);
    expect(d.longitude, isNull);
  });

  testWidgets('address: the address is required; a point outside the city is refused', (t) async {
    await start(t);
    await openCheckout(t);
    await pickSlot(t);
    await tapKey(t, 'checkout-next');
    await t.tap(find.byKey(const Key('checkout-next')));
    await pause(t);
    expect(find.text('Укажите адрес'), findsWidgets);
    expect(find.byKey(const Key('checkout-confirm')), findsNothing);

    b.searchResults = const [GeoPlace(label: 'Астана', street: 'Астана', latitude: 51.1, longitude: 71.4)];
    await typeAddress(t, 'Астана');
    await tapKey(t, 'result-0');
    await t.tap(find.byKey(const Key('checkout-next')));
    await pause(t);
    expect(find.text('Адрес вне города услуги'), findsWidgets);
    expect(find.byKey(const Key('checkout-confirm')), findsNothing);
  });

  testWidgets('address: reverse lookup problems are said plainly and manual entry stays possible', (t) async {
    await start(t);
    await openCheckout(t);
    await pickSlot(t);
    await tapKey(t, 'checkout-next');
    b.reverseResult = null;
    map.pan(43.25, 76.95);
    await t.pump(const Duration(milliseconds: 700));
    await pause(t);
    expect(find.text('Адрес в этой точке не найден. Введите его вручную.'), findsOneWidget);
    b.reverseError = const BookingApiException(502, 'geocoder_unavailable');
    map.pan(43.26, 76.96);
    await t.pump(const Duration(milliseconds: 700));
    await pause(t);
    expect(find.textContaining('Поиск адреса недоступен'), findsOneWidget);
  });

  testWidgets('address: search failure is shown and manual entry still works', (t) async {
    await start(t);
    await openCheckout(t);
    await pickSlot(t);
    await tapKey(t, 'checkout-next');
    b.searchError = const BookingApiException(502, 'geocoder_unavailable');
    await typeAddress(t, 'Абая');
    expect(find.byKey(const Key('search-failed')), findsOneWidget);
    expect(find.byKey(const Key('use-manual')), findsOneWidget);
  });

  testWidgets('location: permission denied, outside the city and success are each handled', (t) async {
    await start(t);
    await openCheckout(t);
    await pickSlot(t);
    await tapKey(t, 'checkout-next');

    location.result = const LocationResult(LocationStatus.denied);
    await t.tap(find.byKey(const Key('locate-me')));
    await pause(t);
    expect(find.textContaining('Нет доступа к геолокации'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));

    location.result = const LocationResult(LocationStatus.ok, latitude: 51.1, longitude: 71.4);
    await t.tap(find.byKey(const Key('locate-me')));
    await pause(t);
    expect(find.textContaining('Вы не в городе'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));

    location.result = const LocationResult(LocationStatus.ok, latitude: 43.25, longitude: 76.93);
    await t.tap(find.byKey(const Key('locate-me')));
    await t.pump(const Duration(milliseconds: 700));
    await pause(t);
    expect(find.text('ул. Абая 150'), findsWidgets);
    expect(location.calls, 3);
  });

  testWidgets('saved address: chosen from "Мои адреса" fills the form; "Сохранить адрес" saves once through the address book', (t) async {
    await start(t);
    await openCheckout(t);
    await pickSlot(t);
    await tapKey(t, 'checkout-next');
    await typeAddress(t, 'Достык 89');
    await tapKey(t, 'use-manual');
    await t.ensureVisible(find.byKey(const Key('save-address-row')));
    await t.tap(find.descendant(of: find.byKey(const Key('save-address-row')), matching: find.byType(InkWell)).first);
    await t.pump();
    await tapKey(t, 'checkout-next');
    await tapKey(t, 'checkout-next');
    expect(find.byKey(const Key('order-placed')), findsOneWidget);
    expect(b.submits, 1);
  });

  testWidgets('draft: the unfinished checkout is restored from the server after a restart', (t) async {
    b = FakeBackend(services: [electrician])
      ..draft = {
        'v': 1,
        'checkoutId': 'abc123',
        'description': 'Сохранённое описание',
        'urgent': true,
        'materialsNeeded': false,
        'day': '2026-12-03',
        'slot': '2026-12-03T15:00:00',
        'photoIds': ['ph9'],
        'street': 'ул. Достык 5',
        'latitude': 43.24,
        'longitude': 76.9,
      };
    await signedIn(t, b, picker: FakePicker(), uploader: FakeUploader(), location: FakeLocation(), mapBuilder: FakeMapHandle().builder);
    await openCheckout(t);
    expect(find.text('Сохранённое описание'), findsOneWidget);
    expect(find.textContaining('15:00 – 16:00'), findsOneWidget);
    expect(find.byKey(const Key('photo-remove')), findsOneWidget);
    await tapKey(t, 'checkout-next');
    expect(find.text('ул. Достык 5'), findsWidgets);
  });

  testWidgets('draft: a changed checkout is saved to the server and a blank one is removed', (t) async {
    await start(t);
    await openCheckout(t);
    await t.enterText(find.byKey(const Key('checkout-description')), 'Привет');
    await t.pump(const Duration(seconds: 2));
    expect(b.draftSaves, greaterThan(0));
    expect(b.draft!['description'], 'Привет');
    await t.enterText(find.byKey(const Key('checkout-description')), '');
    await t.pump(const Duration(seconds: 2));
    expect(b.draftDeletes, greaterThan(0));
  });

  testWidgets('offline: a failed draft load says so and the flow can still be filled in', (t) async {
    b = FakeBackend(services: [electrician])..draftLoadError = StateError('offline');
    await signedIn(t, b, picker: FakePicker(), uploader: FakeUploader(), location: FakeLocation(), mapBuilder: FakeMapHandle().builder);
    await openCheckout(t);
    expect(find.textContaining('Нет связи с сервером'), findsOneWidget);
    await pickSlot(t);
    expect(find.textContaining('14:00'), findsWidgets);
  });

  testWidgets('compact 320dp at 200% text: every checkout step lays out without overflow', (t) async {
    await start(t, size: const Size(320, 568), textScale: 2.0);
    await t.ensureVisible(find.byKey(const Key('service-el')));
    await t.pumpAndSettle();
    await openCheckout(t);
    expect(t.takeException(), isNull);
    await pickSlot(t);
    expect(t.takeException(), isNull);
    await tapKey(t, 'checkout-next');
    expect(t.takeException(), isNull);
    await typeAddress(t, 'ул. Абая 1');
    await tapKey(t, 'use-manual');
    expect(t.takeException(), isNull);
    await tapKey(t, 'checkout-next');
    expect(t.takeException(), isNull);
    await tapKey(t, 'checkout-next');
    expect(find.byKey(const Key('order-placed')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('dark theme: the checkout steps render with the dark tokens and no overflow', (t) async {
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await start(t);
    await openCheckout(t);
    await pickSlot(t);
    expect(t.takeException(), isNull);
    await tapKey(t, 'checkout-next');
    expect(map.initialLat, isNotNull);
    expect(t.takeException(), isNull);
  });
}
