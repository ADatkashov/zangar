import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/services/services_api.dart';
import 'package:zangar_business/ui/services_screen.dart';
import 'package:zangar_design/zangar_design.dart';

OfferService offer({String id = 'o1', int price = 8000, bool active = true}) => OfferService(
    id: id, title: 'Электрик', summary: 'На дом', priceFrom: price, masterName: 'Ерлан', included: const ['Выезд'], workStart: '09:00', workEnd: '13:00', slotMinutes: 60, active: active);

class FakeServices implements ServicesApi {
  FakeServices([List<OfferService>? items]) : items = items ?? [];
  List<OfferService> items;
  Object? listError;
  Object? saveError;
  final calls = <String>[];

  @override
  Future<List<ServiceCategory>> categories() async => const [ServiceCategory(id: 'c1', titleRu: 'Электрика', titleKk: 'Электрика', titleEn: 'Electrical')];

  @override
  Future<List<OfferService>> list() async {
    if (listError != null) throw listError!;
    return List.of(items);
  }

  OfferService _from(String id, OfferInput i, bool active) =>
      OfferService(id: id, title: i.title.trim(), summary: i.summary.trim(), priceFrom: i.priceFrom, masterName: i.masterName.trim(), included: i.included, workStart: i.workStart, workEnd: i.workEnd, slotMinutes: i.slotMinutes, active: active, categoryId: i.categoryId);

  @override
  Future<OfferService> create(OfferInput input) async {
    calls.add('create:${input.title}:${input.priceFrom}');
    if (saveError != null) throw saveError!;
    final o = _from('n${items.length + 1}', input, true);
    items = [...items, o];
    return o;
  }

  @override
  Future<OfferService> update(String id, OfferInput input) async {
    calls.add('update:$id:${input.priceFrom}:${input.workStart}:${input.categoryId}');
    if (saveError != null) throw saveError!;
    final o = _from(id, input, items.firstWhere((x) => x.id == id).active);
    items = [for (final x in items) x.id == id ? o : x];
    return o;
  }

  @override
  Future<OfferService> setActive(String id, {required bool active}) async {
    calls.add('active:$id:$active');
    if (saveError != null) throw saveError!;
    final old = items.firstWhere((x) => x.id == id);
    final o = OfferService(id: id, title: old.title, summary: old.summary, priceFrom: old.priceFrom, masterName: old.masterName, included: old.included, workStart: old.workStart, workEnd: old.workEnd, slotMinutes: old.slotMinutes, active: active);
    items = [for (final x in items) x.id == id ? o : x];
    return o;
  }
}

Future<void> pump(WidgetTester t, FakeServices api, {Size size = const Size(400, 800), double textScale = 1}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    darkTheme: zangarDarkTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: ServicesScreen(api: api),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('list shows the server offers, edit changes the price, the list reloads from the server', (t) async {
    final api = FakeServices([offer(), offer(id: 'o2', active: false)]);
    await pump(t, api);
    expect(find.byKey(const Key('service-o1')), findsOneWidget);
    expect(find.text('В каталоге'), findsOneWidget);
    expect(find.text('Отключена'), findsOneWidget);
    expect(find.textContaining('8 000 ₸'), findsNWidgets(2));
    await t.tap(find.byKey(const Key('service-o1')));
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
    await t.ensureVisible(find.byKey(const Key('svc-save')));
    await t.tap(find.byKey(const Key('svc-save')));
    await t.pumpAndSettle();
    expect(api.calls, isEmpty); // nothing is sent while the form is invalid
    expect(find.text('Обязательное поле'), findsWidgets);
    await t.enterText(find.byKey(const Key('svc-title')), 'Сантехник');
    await t.enterText(find.byKey(const Key('svc-summary')), 'Устраним протечку');
    await t.enterText(find.byKey(const Key('svc-price')), '12000');
    await t.enterText(find.byKey(const Key('svc-master')), 'Айдос');
    await t.enterText(find.byKey(const Key('svc-start')), '25:00');
    await t.ensureVisible(find.byKey(const Key('svc-save')));
    await t.tap(find.byKey(const Key('svc-save')));
    await t.pumpAndSettle();
    expect(find.text('Формат ЧЧ:ММ'), findsOneWidget);
    expect(api.calls, isEmpty);
    await t.enterText(find.byKey(const Key('svc-start')), '09:30');
    await t.ensureVisible(find.byKey(const Key('svc-save')));
    await t.tap(find.byKey(const Key('svc-save')));
    await t.pumpAndSettle();
    expect(api.calls, ['create:Сантехник:12000']);
    expect(find.byKey(const Key('service-n1')), findsOneWidget);
  });

  testWidgets('a server refusal keeps the form and explains it; deactivate and activate follow the server', (t) async {
    final api = FakeServices([offer()]);
    await pump(t, api);
    await t.tap(find.byKey(const Key('service-o1')));
    await t.pumpAndSettle();
    api.saveError = const ServicesApiException(409, 'schedule_locked');
    await t.enterText(find.byKey(const Key('svc-end')), '14:00');
    await t.ensureVisible(find.byKey(const Key('svc-save')));
    await t.tap(find.byKey(const Key('svc-save')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('svc-error')), 100, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('svc-error')), findsOneWidget);
    expect(find.textContaining('Часы работы нельзя менять'), findsOneWidget);
    api.saveError = null;
    await t.scrollUntilVisible(find.byKey(const Key('svc-toggle')), 100, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byKey(const Key('svc-toggle')));
    await t.tap(find.byKey(const Key('svc-toggle')));
    await t.pumpAndSettle();
    expect(api.calls.last, 'active:o1:false');
    expect(find.text('Вернуть в каталог'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('svc-toggle')));
    await t.tap(find.byKey(const Key('svc-toggle')));
    await t.pumpAndSettle();
    expect(api.calls.last, 'active:o1:true');
    expect(find.text('Убрать из каталога'), findsOneWidget);
  });

  testWidgets('catalog visibility changes from the card only after the server accepts it', (t) async {
    final api = FakeServices([offer()]);
    await pump(t, api);
    final action = find.byKey(const Key('service-visibility-o1'));
    expect(find.text('На дом'), findsOneWidget);

    api.saveError = const ServicesApiException(503, 'unavailable');
    await t.tap(action);
    await t.pumpAndSettle();
    expect(find.text('В каталоге'), findsOneWidget);
    expect(find.textContaining('Не удалось сохранить'), findsOneWidget);
    expect(find.byKey(const Key('svc-save')), findsNothing);

    api.saveError = null;
    await t.tap(action);
    await t.pumpAndSettle();
    expect(find.text('Отключена'), findsOneWidget);
    await t.tap(action);
    await t.pumpAndSettle();
    expect(find.text('В каталоге'), findsOneWidget);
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

  test('HttpServicesApi speaks the documented wire format', () async {
    final seen = <String>[];
    Future<http.Response> send(http.BaseRequest Function() build) async {
      final r = build();
      seen.add('${r.method} ${r.url.path} ${r is http.Request ? r.body : ''}');
      final one = {'id': 'o1', 'title': 'Электрик', 'summary': 'x', 'priceFrom': 9500, 'currency': 'KZT', 'city': 'almaty', 'master': {'name': 'Ерлан', 'reviews': 0}, 'included': ['Выезд'], 'hours': {'start': '09:00', 'end': '13:00'}, 'slotMinutes': 60, 'active': false};
      if (r.url.path.endsWith('/o1') && r.method == 'PUT') return http.Response(jsonEncode({...one, 'active': true}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      return http.Response(jsonEncode(r.method == 'GET' ? [one] : one), r.method == 'POST' && !r.url.path.contains('/o1/') ? 201 : 200, headers: {'content-type': 'application/json; charset=utf-8'});
    }

    final api = HttpServicesApi(baseUrl: 'https://x.test', send: send);
    final l = await api.list();
    expect(l.single.active, isFalse);
    const input = OfferInput(title: ' Электрик ', summary: 'x', priceFrom: 9500, masterName: 'Ерлан', included: ['Выезд'], workStart: '09:00', workEnd: '13:00', slotMinutes: 60);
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
}
