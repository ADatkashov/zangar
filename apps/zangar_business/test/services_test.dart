import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/services/services_api.dart';
import 'package:zangar_business/ui/service_photos.dart';
import 'package:zangar_business/ui/services_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'service_fixtures.dart';

/// A valid 1x1 PNG, so `Image.memory` previews decode in widget tests.
final _pngBytes = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=');

Future<void> confirmDeactivate(WidgetTester t) async {
  await t.tap(find.byKey(const Key('svc-deactivate-confirm')));
  await t.pumpAndSettle();
}

Future<void> openPhotos(WidgetTester t) async {
  await t.scrollUntilVisible(find.byKey(const Key('svc-photos-row')), 100, scrollable: find.byType(Scrollable).first);
  await t.ensureVisible(find.byKey(const Key('svc-photos-row')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('svc-photos-row')));
  await t.pumpAndSettle();
}

Future<void> pump(WidgetTester t, FakeServices api, {Size size = const Size(400, 800), double textScale = 1}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ServicesScreen(api: api),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('list shows the server offers, edit changes the price, the list reloads from the server', (t) async {
    final api = FakeServices([offer(), offer(id: 'o2', active: false)]);
    await pump(t, api);
    expect(find.byKey(const Key('service-o1')), findsOneWidget);
    // V3.1 (BZ-V3-090): the list opens on «Активные»; a hidden offer sits under «Неактивные».
    expect(find.text('опубликована'), findsOneWidget);
    expect(find.byKey(const Key('service-o2')), findsNothing);
    expect(find.textContaining('8 000 ₸'), findsOneWidget);
    await t.tap(find.byKey(const Key('svc-filter-inactive')));
    await t.pumpAndSettle();
    expect(find.text('неактивна'), findsOneWidget);
    expect(find.textContaining('8 000 ₸'), findsOneWidget);
    await t.tap(find.byKey(const Key('svc-filter-active')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('service-o1')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('svc-details-edit')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('svc-details-edit')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('svc-price')), '9500');
    await t.ensureVisible(find.byKey(const Key('svc-category')));
    await t.tap(find.byKey(const Key('svc-category')));
    await t.pumpAndSettle();
    await t.tap(find.text('Электрика').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('svc-save')));
    await t.tap(find.byKey(const Key('svc-save')));
    await t.pumpAndSettle();
    expect(api.calls, ['update:o1:9500:09:00:c1']);
    expect(find.textContaining('9 500 ₸'), findsOneWidget);
  });

  testWidgets('a service without a category cannot be saved until one is chosen', (t) async {
    final api = FakeServices([offer(category: null)]);
    await t.pumpWidget(
      MaterialApp(theme: zangarLightTheme(), home: ServiceFormScreen(api: api, existing: api.items.first)),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('svc-save')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('svc-category-error')), findsOneWidget);
    expect(api.calls, isEmpty);
    await t.tap(find.byKey(const Key('svc-category')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('svc-category-c1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('svc-category-error')), findsNothing);
    await t.tap(find.byKey(const Key('svc-save')));
    await t.pumpAndSettle();
    expect(api.calls.single, endsWith(':c1'));
  });

  testWidgets('details: hero from the server row, deactivate confirms then toggles', (t) async {
    final api = FakeServices([offer()]);
    await pump(t, api);
    await t.tap(find.byKey(const Key('service-o1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('svc-details-title')), findsOneWidget);
    expect((t.widget<Text>(find.byKey(const Key('svc-details-title'))).data), 'Электрик');
    expect(find.byKey(const Key('svc-details-banner')), findsNothing); // V3.1: a published offer shows only the badge
    for (var i = 0; i < 6 && find.byKey(const Key('svc-details-toggle')).evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -300));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.byKey(const Key('svc-details-toggle')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('svc-details-toggle')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('svc-deactivate-title')), findsOneWidget);
    await confirmDeactivate(t);
    expect(api.calls, contains('active:o1:false'));
    expect(find.byKey(const Key('svc-details-banner')), findsNothing);
  });

  testWidgets('create validates locally first, then sends once; an empty list and a load failure are shown honestly', (t) async {
    final api = FakeServices()..listError = StateError('offline');
    await pump(t, api);
    expect(find.byKey(const Key('services-error')), findsOneWidget);
    api.listError = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('services-empty')), findsOneWidget);
    await t.tap(find.byKey(const Key('add-service')));
    await t.pumpAndSettle();
    Future<void> next([String key = 'wiz-next']) async {
      await t.ensureVisible(find.byKey(Key(key)));
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
    }

    // Step 1: a category is required before moving on.
    await next();
    expect(find.byKey(const Key('wiz-category-error')), findsOneWidget);
    await t.tap(find.byKey(const Key('wiz-category-c1')));
    await t.pumpAndSettle();
    await next();
    // Step 2: details validate locally.
    await next();
    expect(api.calls, isEmpty); // nothing is sent while a step is invalid
    expect(find.text('Обязательное поле'), findsWidgets);
    await t.enterText(find.byKey(const Key('svc-title')), 'Сантехник');
    await t.enterText(find.byKey(const Key('svc-summary')), 'Устраним протечку');
    await t.enterText(find.byKey(const Key('svc-master')), 'Айдос');
    await next();
    // Step 3: price and working hours.
    await t.ensureVisible(find.byKey(const Key('svc-start')));
    await t.enterText(find.byKey(const Key('svc-start')), '25:00');
    await next();
    expect(find.text('Формат ЧЧ:ММ'), findsOneWidget);
    expect(find.text('Введите целое число'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('svc-start')));
    await t.enterText(find.byKey(const Key('svc-start')), '09:30');
    await t.ensureVisible(find.byKey(const Key('svc-price')));
    await t.enterText(find.byKey(const Key('svc-price')), '12000');
    await next();
    // Step 4: photos are optional; step 5 reviews the real payload and publishes.
    await next();
    expect(find.byKey(const Key('wiz-review-title')), findsOneWidget);
    expect(api.calls, isEmpty);
    await next('svc-publish');
    expect(api.calls, ['create:Сантехник:12000']);
    // Ref 39: publication is confirmed on its own screen before the list reloads.
    expect(find.byKey(const Key('svc-published')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('svc-published-title'))).data, 'Услуга успешно опубликована!');
    expect(t.widget<Text>(find.byKey(const Key('svc-published-offer'))).data, 'Сантехник');
    expect(find.textContaining('000 ₸'), findsOneWidget); // formatPrice groups with a non-breaking space
    await t.scrollUntilVisible(find.byKey(const Key('svc-published-done')), 120);
    await t.ensureVisible(find.byKey(const Key('svc-published-done')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('svc-published-done')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('service-n1')), findsOneWidget);
  });

  testWidgets('a server refusal keeps the form and explains it; deactivate and activate follow the server', (t) async {
    final api = FakeServices([offer()]);
    await pump(t, api);
    await t.tap(find.byKey(const Key('service-o1')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('svc-details-edit')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('svc-details-edit')));
    await t.pumpAndSettle();
    api.saveError = const ServicesApiException(409, 'schedule_locked');
    await t.scrollUntilVisible(find.byKey(const Key('svc-end')), 100, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('svc-end')), '14:00');
    await t.ensureVisible(find.byKey(const Key('svc-save')));
    await t.tap(find.byKey(const Key('svc-save')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('svc-error')), 100, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('svc-error')), findsOneWidget);
    expect(find.textContaining('Часы работы нельзя менять'), findsOneWidget);
    api.saveError = null;
    await t.scrollUntilVisible(find.byKey(const Key('svc-toggle')), -100, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    // Ref 44: cancelling the confirmation sheet sends nothing to the server.
    await t.tap(find.byKey(const Key('svc-toggle')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('svc-deactivate-title')), findsOneWidget);
    await t.tap(find.byKey(const Key('svc-deactivate-cancel')));
    await t.pumpAndSettle();
    expect(api.calls, isNot(contains('active:o1:false')));
    await t.scrollUntilVisible(find.byKey(const Key('svc-toggle')), -100, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('svc-toggle')));
    await t.pumpAndSettle();
    await confirmDeactivate(t);
    expect(api.calls.last, 'active:o1:false');
    await t.scrollUntilVisible(find.text('Скрыта из каталога'), -100, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    expect(find.text('Скрыта из каталога'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('svc-toggle')), -100, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('svc-toggle')));
    await t.pumpAndSettle();
    expect(api.calls.last, 'active:o1:true');
    await t.scrollUntilVisible(find.text('Видна клиентам в каталоге'), -100, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    expect(find.text('Видна клиентам в каталоге'), findsOneWidget);
  });

  testWidgets('catalog visibility changes from the details only after the server accepts it', (t) async {
    final api = FakeServices([offer()]);
    await pump(t, api);
    await t.tap(find.byKey(const Key('service-o1')));
    await t.pumpAndSettle();
    Future<void> action() async {
      await t.ensureVisible(find.byKey(const Key('svc-details-toggle')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('svc-details-toggle')));
      await t.pumpAndSettle();
    }

    String state() => t.widget<ZStatusBadge>(find.descendant(of: find.byKey(const Key('svc-details-status')), matching: find.byType(ZStatusBadge))).label;

    api.saveError = const ServicesApiException(503, 'unavailable');
    final published = state();
    await action();
    // Ref 44: the API is called only after the sheet is confirmed.
    expect(find.byKey(const Key('svc-deactivate-title')), findsOneWidget);
    expect(api.calls, isEmpty);
    await confirmDeactivate(t);
    expect(state(), published);
    expect(find.textContaining('Не удалось сохранить'), findsOneWidget);
    expect(find.byKey(const Key('svc-save')), findsNothing);

    api.saveError = null;
    await action();
    await confirmDeactivate(t);
    expect(state(), isNot(published));
    await action();
    expect(state(), published);
    expect(api.calls, ['active:o1:false', 'active:o1:false', 'active:o1:true']);
  });

  testWidgets('320 dp at 200% text, dark: list and form lay out without overflow', (t) async {
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    final api = FakeServices([offer()]);
    await pump(t, api, size: const Size(320, 640), textScale: 2);
    expect(t.takeException(), isNull);
    await t.tap(find.byKey(const Key('service-o1')));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('photos of an existing service: pick, reserve, PUT and confirm with a local preview', (t) async {
    final api = FakeServices([offer()]);
    final uploader = FakePhotoUploader();
    t.view.physicalSize = const Size(400, 1800) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ServiceFormScreen(api: api, existing: offer(), photoPicker: FakePhotoPicker(_pngBytes), photoUploader: uploader),
      ),
    );
    await t.pumpAndSettle();

    await openPhotos(t);
    await t.ensureVisible(find.byKey(const Key('svc-photos-add')));
    expect(find.textContaining('не отображаются'), findsNothing); // read side exists since API 1.32.0: no stale note
    await t.tap(find.byKey(const Key('svc-photos-add')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('svc-photo-preview-0')), findsOneWidget);
    expect(find.text('Выбрано'), findsOneWidget);
    expect(api.galleryRequests, isEmpty);

    await t.ensureVisible(find.byKey(const Key('svc-photos-upload')));
    await t.tap(find.byKey(const Key('svc-photos-upload')));
    await t.pumpAndSettle();
    expect(api.galleryRequests, ['o1:image/png:${_pngBytes.length}']);
    expect(uploader.puts, ['https://storage.test/put/o1:image/png:${_pngBytes.length}']);
    expect(api.galleryConfirmed, ['o1:aaaaaaaaaaaa:image/png:${_pngBytes.length}']);
    expect(find.text('Загружено'), findsOneWidget);
    expect(find.byKey(const Key('svc-photo-remove-0')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('photos: existing gallery loads from the server and deletes only after confirmation', (t) async {
    final api = FakeServices([offer()])
      ..galleryData = const [
        GalleryImage(id: 'g1', url: 'https://storage.test/view/g1', revision: 'bbbbbbbbbbbb', order: 0, available: true),
        GalleryImage(id: 'g2', revision: 'cccccccccccc', order: 1, available: false),
      ];
    t.view.physicalSize = const Size(400, 1800) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ServiceFormScreen(
          api: api,
          existing: offer(),
          photoPicker: FakePhotoPicker(_pngBytes),
          photoUploader: FakePhotoUploader(),
        ),
      ),
    );
    await t.pumpAndSettle();
    await openPhotos(t);
    expect(find.byKey(const Key('svc-gallery-g1')), findsOneWidget); // available row renders
    expect(find.byKey(const Key('svc-gallery-g2')), findsNothing); // hidden row is not offered for deletion again
    await t.ensureVisible(find.byKey(const Key('svc-gallery-delete-g1')));
    await t.tap(find.byKey(const Key('svc-gallery-delete-g1')));
    await t.pumpAndSettle();
    expect(find.text('Удалить фото?'), findsOneWidget);
    await t.tap(find.text('Отмена'));
    await t.pumpAndSettle();
    expect(api.galleryDeleted, isEmpty); // cancel sends nothing
    await t.tap(find.byKey(const Key('svc-gallery-delete-g1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('svc-gallery-delete-confirm')));
    await t.pumpAndSettle();
    expect(api.galleryDeleted, ['o1:g1']);
    expect(find.byKey(const Key('svc-gallery-g1')), findsNothing);
  });

  testWidgets('service form shows server order counters; a failure retries without blocking the form', (t) async {
    final api = FakeServices([offer()])
      ..statsData = const ServiceStats(
        serviceId: 'o1',
        ordersTotal: 14,
        completedOrders: 9,
        activeOrders: 3,
        cancelledOrders: 1,
        declinedOrders: 1,
      );
    t.view.physicalSize = const Size(400, 1900) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ServiceFormScreen(
          api: api,
          existing: offer(),
          photoPicker: FakePhotoPicker(_pngBytes),
          photoUploader: FakePhotoUploader(),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('service-stats')), 100, scrollable: find.byType(Scrollable).first);
    expect(find.text('Статистика услуги'), findsOneWidget);
    expect(find.text('14'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
  });

  testWidgets('service form: a failed statistics load retries without blocking the form', (t) async {
    final failing = FakeServices([offer()])..statsError = const ServicesApiException(502, 'http_502');
    t.view.physicalSize = const Size(400, 1900) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ServiceFormScreen(
          api: failing,
          existing: offer(),
          photoPicker: FakePhotoPicker(_pngBytes),
          photoUploader: FakePhotoUploader(),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('service-stats')), 100, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('service-stats-failed')), findsOneWidget);
    failing.statsError = null;
    await t.tap(find.byKey(const Key('service-stats-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('service-stats')), findsOneWidget);
    expect(find.byKey(const Key('svc-save')), findsOneWidget); // the form itself was never blocked
  });

  testWidgets('photos: an invalid pick is rejected locally and a failed PUT explains itself', (t) async {
    final api = FakeServices([offer()]);
    final uploader = FakePhotoUploader()..error = StateError('offline');

    Future<void> pumpForm(Uint8List bytes) async {
      t.view.physicalSize = const Size(400, 1800) * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      t.platformDispatcher.localesTestValue = [const Locale('ru')];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);
      await t.pumpWidget(
        MaterialApp(
          // A fresh app per pump: the photo page pushed by the previous one must not stay on top.
          key: ValueKey('app-${bytes.length}-${bytes.first}'),
          theme: zangarLightTheme(),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // A fresh key per pump: element reconciliation would otherwise reuse the section state (and its picker).
          home: ServiceFormScreen(
            key: ValueKey('form-${bytes.length}-${bytes.first}'),
            api: api,
            existing: offer(),
            photoPicker: FakePhotoPicker(bytes),
            photoUploader: uploader,
          ),
        ),
      );
      await t.pumpAndSettle();
      await openPhotos(t);
      await t.ensureVisible(find.byKey(const Key('svc-photos-add')));
    }

    await pumpForm(Uint8List.fromList([1, 2, 3, 4]));
    await t.tap(find.byKey(const Key('svc-photos-add')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('svc-photos-error')), findsOneWidget);
    expect(find.textContaining('JPEG, PNG или WebP'), findsOneWidget);
    expect(find.byKey(const Key('svc-photo-preview-0')), findsNothing);

    await pumpForm(_pngBytes);
    await t.tap(find.byKey(const Key('svc-photos-add')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('svc-photos-upload')));
    await t.tap(find.byKey(const Key('svc-photos-upload')));
    await t.pumpAndSettle();
    expect(api.galleryRequests, ['o1:image/png:${_pngBytes.length}']);
    expect(api.galleryConfirmed, isEmpty);
    expect(find.text('Ошибка загрузки'), findsOneWidget);
    expect(find.byKey(const Key('svc-photos-error')), findsOneWidget);
  });

  test('HttpServicesApi gallery reserve and confirm speak the documented wire format', () async {
    final seen = <String>[];
    Future<http.Response> send(http.BaseRequest Function() build) async {
      final r = build();
      seen.add('${r.method} ${r.url.path} ${r is http.Request ? r.body : ''}');
      if (r.url.path.endsWith('/gallery/confirm')) return http.Response('', 204);
      return http.Response(
        jsonEncode({
          'uploadUrl': 'https://storage.test/put?sig=1',
          'revision': 'bbbbbbbbbbbb',
          'expiresAt': '2026-12-12T10:00:00Z',
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }

    final api = HttpServicesApi(baseUrl: 'https://x.test', send: send);
    final upload = await api.requestGalleryUpload('o1', contentType: 'image/png', sizeBytes: 123);
    expect(upload.uploadUrl, 'https://storage.test/put?sig=1');
    expect(upload.revision, 'bbbbbbbbbbbb');
    await api.confirmGalleryUpload('o1', contentType: 'image/png', sizeBytes: 123, revision: upload.revision);
    expect(seen, [
      'POST /api/v1/partner/services/o1/gallery {"contentType":"image/png","sizeBytes":123}',
      'POST /api/v1/partner/services/o1/gallery/confirm {"contentType":"image/png","sizeBytes":123,"revision":"bbbbbbbbbbbb"}',
    ]);
  });

  test('HttpServicePhotoUploader PUTs the bytes without an Authorization header', () async {
    final seen = <String>[];
    final client = MockClient((request) async {
      seen.add(
        '${request.method} ${request.url} ct=${request.headers['Content-Type']} auth=${request.headers['Authorization']} len=${request.bodyBytes.length}',
      );
      return http.Response('', request.url.path.contains('fail') ? 500 : 200);
    });
    final uploader = HttpServicePhotoUploader(client: client);
    await uploader.put('https://storage.test/put?sig=1', _pngBytes, 'image/png');
    expect(seen, ['PUT https://storage.test/put?sig=1 ct=image/png auth=null len=${_pngBytes.length}']);
    await expectLater(uploader.put('https://storage.test/fail', _pngBytes, 'image/png'), throwsStateError);
  });

  test('HttpServicesApi speaks the documented wire format', () async {
    final seen = <String>[];
    Future<http.Response> send(http.BaseRequest Function() build) async {
      final r = build();
      seen.add('${r.method} ${r.url.path} ${r is http.Request ? r.body : ''}');
      final one = {
        'id': 'o1',
        'title': 'Электрик',
        'summary': 'x',
        'priceFrom': 9500,
        'currency': 'KZT',
        'city': 'almaty',
        'master': {'name': 'Ерлан', 'reviews': 0},
        'included': ['Выезд'],
        'hours': {'start': '09:00', 'end': '13:00'},
        'slotMinutes': 60,
        'active': false,
      };
      if (r.url.path.endsWith('/o1') && r.method == 'PUT') {
        return http.Response(
          jsonEncode({...one, 'active': true}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response(
        jsonEncode(r.method == 'GET' ? [one] : one),
        r.method == 'POST' && !r.url.path.contains('/o1/') ? 201 : 200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }

    final api = HttpServicesApi(baseUrl: 'https://x.test', send: send, companyCity: () async => 'almaty');
    final l = await api.list();
    expect(l.single.active, isFalse);
    const input = OfferInput(
      title: ' Электрик ',
      summary: 'x',
      priceFrom: 9500,
      masterName: 'Ерлан',
      included: ['Выезд'],
      workStart: '09:00',
      workEnd: '13:00',
      slotMinutes: 60,
    );
    await api.create(input);
    await api.update('o1', input);
    await api.setActive('o1', active: true);
    await api.setActive('o1', active: false);
    expect(seen[1], contains('POST /api/v1/partner/services {"title":"Электрик"'));
    expect(seen[1], contains('"city":"almaty"'));
    expect(seen[2], isNot(contains('city'))); // an edit never sends the city
    expect(seen[2], startsWith('PUT /api/v1/partner/services/o1 '));
    expect(seen[3], 'POST /api/v1/partner/services/o1/activate ');
    expect(seen[4], 'POST /api/v1/partner/services/o1/deactivate ');
  });

  test('a new service is listed in the company city or the picked one, never in an assumed one', () async {
    final sent = <String>[];
    Future<http.Response> send(http.BaseRequest Function() build) async {
      final r = build() as http.Request;
      sent.add('${r.method} ${r.url.path}?${r.url.query} ${r.body}');
      if (r.method == 'GET') {
        return http.Response.bytes(utf8.encode('[{"slug":"astana","name":"Астана"}]'), 200, headers: {'content-type': 'application/json'});
      }
      return http.Response('{"code":"invalid_city"}', 422);
    }

    const input = OfferInput(title: 'x', summary: 'x', priceFrom: 1, masterName: 'm', included: [], workStart: '09:00', workEnd: '13:00', slotMinutes: 60);
    for (final resolve in <Future<String?> Function()?>[null, () async => null, () async => ' ', () async => throw Exception('offline')]) {
      final api = HttpServicesApi(baseUrl: 'https://x.test', send: send, companyCity: resolve);
      expect(await api.listingCity(), isNull);
      await expectLater(api.create(input), throwsA(isA<ServicesApiException>().having((e) => e.cityRequired, 'cityRequired', isTrue)));
    }
    expect(sent, isEmpty); // without a city nothing is sent

    final company = HttpServicesApi(baseUrl: 'https://x.test', send: send, companyCity: () async => 'astana');
    await expectLater(company.create(input), throwsA(isA<ServicesApiException>().having((e) => e.invalidCity, 'invalidCity', isTrue)));
    expect(sent.single, contains('"city":"astana"'));

    final picked = HttpServicesApi(baseUrl: 'https://x.test', send: send);
    await expectLater(picked.create(const OfferInput(title: 'x', summary: 'x', priceFrom: 1, masterName: 'm', included: [], workStart: '09:00', workEnd: '13:00', slotMinutes: 60, city: 'shymkent')), throwsA(isA<ServicesApiException>()));
    expect(sent.last, contains('"city":"shymkent"'));

    expect((await picked.cities('kk')).single.name, 'Астана');
    expect(sent.last, startsWith('GET /api/v1/me/geo/cities?lang=kk'));
  });
}
