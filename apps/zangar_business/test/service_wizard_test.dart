import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/ui/service_wizard.dart';
import 'package:zangar_design/zangar_design.dart';

import 'service_fixtures.dart' show FakePhotoPicker, FakePhotoUploader, FakeServices;

final _png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0]);

Future<void> _pump(WidgetTester t, FakeServices api, {Size size = const Size(400, 800), double scale = 1, String lang = 'ru', Brightness b = Brightness.light, FakePhotoPicker? picker, FakePhotoUploader? uploader}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    darkTheme: zangarDarkTheme(),
    themeMode: b == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    locale: Locale(lang),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: ServiceWizardScreen(api: api, photoPicker: picker, photoUploader: uploader),
  ));
  await t.pumpAndSettle();
}

void main() {
  for (final lang in ['ru', 'kk', 'en']) {
    for (final b in [Brightness.light, Brightness.dark]) {
      testWidgets('five steps lay out at 320 dp / 200% text in $lang $b', (t) async {
        await _pump(t, FakeServices(), size: const Size(320, 640), scale: 2, lang: lang, b: b);
        Future<void> next() async {
          await t.ensureVisible(find.byKey(const Key('wiz-next')));
          await t.pumpAndSettle();
          await t.tap(find.byKey(const Key('wiz-next')));
          await t.pumpAndSettle();
        }

        expect(find.byKey(const Key('wiz-stepper')), findsOneWidget);
        await t.ensureVisible(find.byKey(const Key('wiz-category-c1')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('wiz-category-c1')));
        await t.pumpAndSettle();
        await next();
        await t.enterText(find.byKey(const Key('svc-title')), 'Очень длинное название услуги, которое не помещается в одну строку');
        await t.enterText(find.byKey(const Key('svc-summary')), 'Описание');
        await t.enterText(find.byKey(const Key('svc-master')), 'Айдос');
        await next();
        await t.enterText(find.byKey(const Key('svc-price')), '5000');
        await next();
        expect(find.byKey(const Key('wiz-photo-add')), findsOneWidget);
        await next();
        expect(find.byKey(const Key('svc-publish')), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('back keeps entered data; photos are picked locally and uploaded after publish', (t) async {
    final api = FakeServices();
    final uploader = FakePhotoUploader();
    await _pump(t, api, picker: FakePhotoPicker(_png), uploader: uploader);
    Future<void> tapKey(String k) async {
      await t.ensureVisible(find.byKey(Key(k)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(k)));
      await t.pumpAndSettle();
    }

    await tapKey('wiz-category-c1');
    await tapKey('wiz-next');
    await t.enterText(find.byKey(const Key('svc-title')), 'Розетка');
    await t.enterText(find.byKey(const Key('svc-summary')), 'Замена');
    await t.enterText(find.byKey(const Key('svc-master')), 'Айдос');
    await tapKey('wiz-next');
    await t.tap(find.byTooltip('Назад')); // V3.1: the app bar arrow steps back
    await t.pumpAndSettle();
    expect(t.widget<TextField>(find.byKey(const Key('svc-title'))).controller!.text, 'Розетка');
    await tapKey('wiz-next');
    await t.enterText(find.byKey(const Key('svc-price')), '3000');
    await tapKey('wiz-next');
    await tapKey('wiz-photo-add');
    expect(find.byKey(const Key('wiz-photo-0')), findsOneWidget);
    await tapKey('wiz-next');
    expect(api.calls, isEmpty);
    await tapKey('svc-publish');
    expect(api.calls.first, 'create:Розетка:3000');
    expect(api.galleryRequests, isNotEmpty);
  });
}
