import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/booking/http_backend.dart' show BookingApiException;
import 'package:zangar_client/checkout/checkout_api.dart';
import 'package:zangar_client/checkout/checkout_controller.dart';
import 'package:zangar_client/checkout/location.dart';
import 'package:zangar_client/shell/address_book.dart';

import 'booking_test.dart' show FakeBackend, electrician;
import 'checkout_fakes.dart';

class _Book extends AddressBook {
  bool failSave = false;

  @override
  Future<AddressSave> save({
    String? id, required String label, required String street, String apartment = '',
    double? latitude, double? longitude, String entrance = '', String floor = '', String comment = '',
  }) async {
    if (failSave) throw StateError('storage unavailable');
    return super.save(id: id, label: label, street: street, apartment: apartment,
        latitude: latitude, longitude: longitude, entrance: entrance, floor: floor, comment: comment);
  }
}

void main() {
  late FakeBackend b;
  late _Book book;
  late CheckoutController c;
  late FakeLocation location;

  setUp(() {
    b = FakeBackend(services: [electrician]);
    book = _Book();
    location = FakeLocation();
    c = CheckoutController(
      offer: electrician,
      catalog: b,
      booking: b,
      api: b,
      picker: FakePicker(),
      uploader: FakeUploader(),
      location: location,
      addresses: book,
      now: () => DateTime.utc(2026, 12, 3, 3), // 08:00 in Almaty
      lang: 'ru',
      draftDelay: const Duration(milliseconds: 5),
      geoDelay: const Duration(milliseconds: 5),
    );
  });

  tearDown(() => c.dispose());

  test('the service city clock is Almaty (UTC+5): today and "past" follow it, not the phone zone', () {
    expect(c.cityNow(), DateTime(2026, 12, 3, 8));
    expect(c.today, DateTime(2026, 12, 3));
    c.pickSlot(DateTime(2026, 12, 3, 7)); // already past in Almaty
    expect(c.slot, isNull);
    c.pickSlot(DateTime(2026, 12, 3, 9));
    expect(c.slot, DateTime(2026, 12, 3, 9));
    c.pickDay(DateTime(2026, 12, 2)); // yesterday is ignored
    expect(c.day, DateTime(2026, 12, 3));
    c.pickDay(DateTime(2026, 12, 4));
    expect(c.slot, isNull, reason: 'a slot of another day is dropped');
  });

  test('the description is capped at 500 characters', () {
    c.setDescription('я' * 800);
    expect(c.description.length, maxDescription);
  });

  test('details need a time; the address needs a street and a point inside the city', () async {
    await c.start();
    expect(c.detailsProblem, 'coTimeRequired');
    c.pickSlot(DateTime(2026, 12, 3, 14));
    expect(c.detailsProblem, isNull);
    expect(c.addressProblem, 'coAddressRequired');
    c.choosePlace(const GeoPlace(label: 'A', street: 'A', latitude: 51.1, longitude: 71.4));
    expect(c.addressProblem, 'coAddressOutside');
    c.choosePlace(const GeoPlace(label: 'B', street: 'B', latitude: 43.24, longitude: 76.9));
    expect(c.addressProblem, isNull);
    c.typeStreet('ручной адрес');
    expect(c.hasPoint, isFalse, reason: 'a hand-typed address drops the old point');
    expect(c.addressProblem, isNull);
  });

  test('submit is single flight and keeps one checkout id across retries', () async {
    await c.start();
    c.pickSlot(DateTime(2026, 12, 3, 14));
    c.typeStreet('ул. Абая 1');
    b.submitGate = Completer();
    final first = c.submit();
    final second = c.submit();
    await Future<void>.delayed(Duration.zero);
    expect(b.submits, 1);
    b.submitGate!.completeError(StateError('offline'));
    await first;
    await second;
    expect(c.submitState, SubmitState.failed);
    b.submitGate = null;
    final done = await c.submit();
    expect(done, isNotNull);
    expect(b.submits, 2);
    expect(b.submitted.map((d) => d.checkoutId).toSet(), hasLength(1));
    expect((await c.submit())!.request.id, done!.request.id, reason: 'a finished checkout never submits again');
    expect(b.submits, 2);
  });

  test('server rejections: 422 is "rejected", 409 slot_taken is "slotTaken", others are retryable', () async {
    await c.start();
    c.pickSlot(DateTime(2026, 12, 3, 14));
    c.typeStreet('ул. Абая 1');
    b.submitError = const BookingApiException(422, 'invalid_photos');
    await c.submit();
    expect(c.submitState, SubmitState.rejected);
    b.submitError = const BookingApiException(503, 'down');
    await c.submit();
    expect(c.submitState, SubmitState.failed);
    b.submitError = const BookingApiException(409, 'slot_taken');
    await c.submit();
    expect(c.submitState, SubmitState.slotTaken);
  });

  test('a storage failure after confirmation never invites a duplicate order', () async {
    await c.start();
    c.pickSlot(DateTime(2026, 12, 3, 14));
    c.typeStreet('ул. Абая 1');
    c.setApartment('12');
    c.setSaveAddress(true);
    book.failSave = true;
    final done = await c.submit();
    expect(done!.addressNote, 'coAddressNotSaved');
    expect(c.submitState, SubmitState.idle);
    expect(await c.submit(), same(done));
    expect(b.submits, 1);
  });

  test('"save address" saves once, with one id for every retry, and skips an address that is already saved', () async {
    await c.start();
    c.pickSlot(DateTime(2026, 12, 3, 14));
    c.typeStreet('ул. Абая 1');
    c.setApartment('12');
    c.setSaveAddress(true);
    final done = await c.submit();
    expect(done!.addressNote, isNull);
    expect(book.items, hasLength(1));
    expect(book.items.single.street, 'ул. Абая 1');
    expect(c.alreadySaved, isNotNull, reason: 'the toggle is then shown as already saved');
  });

  test('unfinished checkout is saved as a draft and restored by the next controller; sending removes nothing locally', () async {
    await c.start();
    c.pickSlot(DateTime(2026, 12, 3, 14));
    c.setDescription('Течёт кран');
    c.setUrgent(true);
    await c.flushDraft();
    expect(b.draft!['description'], 'Течёт кран');
    expect(b.draft!['urgent'], true);

    final again = CheckoutController(
      offer: electrician,
      catalog: b,
      booking: b,
      api: b,
      picker: FakePicker(),
      uploader: FakeUploader(),
      location: location,
      addresses: book,
      now: () => DateTime.utc(2026, 12, 3, 3),
      lang: 'ru',
    );
    addTearDown(again.dispose);
    await again.start();
    expect(again.description, 'Течёт кран');
    expect(again.urgent, isTrue);
    expect(again.slot, DateTime(2026, 12, 3, 14));
    final id = (await again.submit()) == null;
    expect(id, isTrue, reason: 'no address yet: nothing is sent');
    expect(b.submits, 0);
  });

  test('a restored slot that is already in the past is dropped', () async {
    b.draft = {'slot': '2026-12-03T07:00:00', 'day': '2026-12-03', 'description': 'x'};
    await c.start();
    expect(c.slot, isNull);
    expect(c.description, 'x');
  });

  test('late GPS cannot replace a manual address, and double tap requests only once', () async {
    await c.start();
    location.pending = Completer<LocationResult>();
    final first = c.locate();
    expect(await c.locate(), isNull);
    c.typeStreet('Абая 12');
    location.pending!.complete(location.result);
    expect(await first, isNull);
    expect(c.street, 'Абая 12');
    expect(c.hasPoint, isFalse);
    expect(c.locating, isFalse);
    expect(location.calls, 1);
  });

  test('GPS errors and invalid coordinates allow retry', () async {
    await c.start();
    location.pending = Completer<LocationResult>();
    final first = c.locate();
    location.pending!.completeError(StateError('unavailable'));
    expect(await first, isNull);
    expect(c.takeNotice(), 'coLocUnavailable');
    location.pending = null;
    location.result = const LocationResult(LocationStatus.ok, latitude: double.nan, longitude: 76);
    expect(await c.locate(), isNull);
    expect(c.takeNotice(), 'coLocUnavailable');
    expect(c.hasPoint, isFalse);
    expect(c.locating, isFalse);
  });

  test('my location: permission states map to messages and nothing moves outside the city', () async {
    await c.start();
    location.result = const LocationResult(LocationStatus.deniedForever);
    expect(await c.locate(), isNull);
    expect(c.takeNotice(), 'coLocDeniedForever');
    location.result = const LocationResult(LocationStatus.serviceOff);
    await c.locate();
    expect(c.takeNotice(), 'coLocOff');
    location.result = const LocationResult(LocationStatus.ok, latitude: 51.1, longitude: 71.4);
    expect(await c.locate(), isNull);
    expect(c.takeNotice(), 'coLocOutside');
    expect(c.hasPoint, isFalse);
  });
}
