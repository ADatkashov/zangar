import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/services/services_api.dart';
import 'package:zangar_business/ui/service_wizard.dart';
import 'package:zangar_design/zangar_design.dart';

import 'service_fixtures.dart';

Future<void> pump(WidgetTester t, FakeServices api, {String lang = 'ru', ThemeMode mode = ThemeMode.light, Size size = const Size(400, 900), double textScale = 1}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      locale: Locale(lang),
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      themeMode: mode,
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(textScale)), child: w!),
      home: ServiceWizardScreen(api: api),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

/// Text fields of step 2; the body is a lazy list, so each one is scrolled to first.
Future<void> fillDetails(WidgetTester t) async {
  await tapKey(t, 'wiz-category-c1');
  await tapKey(t, 'wiz-next');
  for (final (key, value) in const [('svc-title', 'Сантехник'), ('svc-summary', 'Устраним протечку'), ('svc-master', 'Айдос')]) {
    await show(t, key);
    await t.enterText(find.byKey(Key(key)), value);
  }
  // V3.1 (BZ-V3-094, 106): the city is chosen on the price step.
  await tapKey(t, 'wiz-next');
}

Future<void> show(WidgetTester t, String key) async {
  final list = find.byType(Scrollable).first;
  await t.drag(list, const Offset(0, 3000));
  await t.pumpAndSettle();
  await t.scrollUntilVisible(find.byKey(Key(key)), 120, scrollable: list);
  await t.pumpAndSettle();
}

Future<void> finish(WidgetTester t) async {
  await show(t, 'svc-price');
  await t.enterText(find.byKey(const Key('svc-price')), '12000');
  await tapKey(t, 'wiz-next');
  await tapKey(t, 'wiz-next');
}

Future<void> pick(WidgetTester t, String name) async {
  await show(t, 'svc-city');
  await tapKey(t, 'svc-city');
  await t.tap(find.text(name).last);
  await t.pumpAndSettle();
  await tapKey(t, 'svc-city-done');
}

void main() {
  testWidgets('a company with a city is not asked and the wizard sends no city of its own', (t) async {
    final api = FakeServices();
    await pump(t, api);
    await fillDetails(t);
    expect(find.byKey(const Key('svc-city')), findsNothing);
    expect(find.byKey(const Key('svc-city-company')), findsOneWidget); // the company city is only shown
    await finish(t);
    await tapKey(t, 'svc-publish');
    expect(api.lastInput!.city, isNull);
  });

  testWidgets('a company without a city must pick a real one; nothing is preselected', (t) async {
    final api = FakeServices()..companyCity = null;
    await pump(t, api);
    await fillDetails(t);
    await show(t, 'svc-city');
    expect(find.text('Выберите город'), findsOneWidget);
    await tapKey(t, 'wiz-next');
    await show(t, 'svc-city'); // still on the price step
    expect(find.text('Обязательное поле'), findsOneWidget);
    expect(api.calls, isEmpty);
    await pick(t, 'Шымкент');
    await finish(t);
    await show(t, 'wiz-review-city');
    expect(find.text('Шымкент'), findsOneWidget);
    await tapKey(t, 'svc-publish');
    expect(api.lastInput!.city, 'shymkent');
  });

  testWidgets('a city list failure is shown and retried; an empty directory blocks publishing', (t) async {
    final api = FakeServices()
      ..companyCity = null
      ..citiesError = StateError('offline');
    await pump(t, api);
    await fillDetails(t);
    await show(t, 'svc-city-error');
    expect(find.text('Не удалось загрузить список городов'), findsOneWidget);
    api
      ..citiesError = null
      ..cityList = const [];
    await tapKey(t, 'svc-city-retry');
    await show(t, 'svc-city-empty');
    await tapKey(t, 'wiz-next');
    await show(t, 'svc-city-empty');
    expect(api.calls, isEmpty);
  });

  testWidgets('a city the server rejects is asked again', (t) async {
    final api = FakeServices()..saveError = const ServicesApiException(422, 'invalid_city');
    await pump(t, api);
    await fillDetails(t);
    await finish(t);
    await tapKey(t, 'svc-publish');
    await show(t, 'svc-error');
    expect(find.text('Этот город сейчас недоступен. Выберите другой.'), findsOneWidget);
    api.saveError = null;
    await pick(t, 'Астана');
    await finish(t);
    await tapKey(t, 'svc-publish');
    expect(api.lastInput!.city, 'astana');
  });

  for (final (lang, hint) in const [('ru', 'Выберите город'), ('kk', 'Қаланы таңдаңыз'), ('en', 'Choose a city')]) {
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('city choice in $lang, ${mode.name}, 320 dp with large text', (t) async {
        final api = FakeServices()..companyCity = null;
        await pump(t, api, lang: lang, mode: mode, size: const Size(320, 800), textScale: 1.6);
        await fillDetails(t);
        await show(t, 'svc-city');
        expect(find.text(hint), findsOneWidget);
        expect(api.cityLangs.toSet(), {lang});
        expect(t.takeException(), isNull);
      });
    }
  }
}
