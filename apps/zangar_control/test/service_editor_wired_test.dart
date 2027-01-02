import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/catalog/service_editor_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/ui/catalog_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'support/admin_fakes.dart' show FakeAdmin;

class FakeEditor implements ServiceEditorApi {
  final calls = <String>[];
  ServiceDraft? lastDraft;
  List<ServiceAttribute>? lastAttrs;
  Object? getError;
  Object? updateError;
  Object? attrError;

  ServiceDetail detail(String id) => ServiceDetail(
    id: id,
    partnerId: 'p1',
    partnerName: 'Мастер ТОО',
    city: 'almaty',
    title: 'Электрик',
    summary: 'Описание',
    priceFrom: 12000,
    currency: 'KZT',
    priceType: 'from',
    durationMinutes: 90,
    active: true,
    featured: false,
    onlinePayment: true,
    requiresVisit: false,
    imageCount: 2,
    specialistCount: 3,
    categoryId: 'c1',
    attributes: const [ServiceAttribute(code: 'brand', value: 'ZANGAR')],
  );

  @override
  Future<ServiceDetail> create(ServiceDraft d) async {
    calls.add('create');
    lastDraft = d;
    return detail('new-1');
  }

  @override
  Future<ServiceDetail> get(String id) async {
    calls.add('get:$id');
    if (getError != null) throw getError!;
    return detail(id);
  }

  @override
  Future<ServiceDetail> update(String id, ServiceDraft d) async {
    calls.add('update:$id');
    lastDraft = d;
    if (updateError != null) throw updateError!;
    return detail(id);
  }

  @override
  Future<List<ServiceAttribute>> attributes(String id) async => const [];

  @override
  Future<List<ServiceAttribute>> replaceAttributes(String id, List<ServiceAttribute> items) async {
    calls.add('attrs:$id');
    lastAttrs = items;
    if (attrError != null) throw attrError!;
    return items;
  }
}

Future<void> _pump(WidgetTester t, FakeEditor editor, {ControlAccess? access, FakePartners? partners, Size size = const Size(1000, 1800)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: CatalogScreen(catalog: FakeCatalog(), editor: editor, partners: partners ?? (FakePartners()..partnerItems = [const Partner(id: 'p1', name: 'Мастер ТОО')]), access: access),
  ));
  await t.pumpAndSettle();
}

Future<void> _type(WidgetTester t, String key, String text) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.enterText(find.byKey(Key(key)), text);
  await t.pump();
}

Future<void> _pick(WidgetTester t, String key, String label) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.text(label).last);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('create: validation first, then create + attributes with a client key', (t) async {
    final api = FakeEditor();
    await _pump(t, api);
    await t.tap(find.byKey(const Key('cat-add-service')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('se-title-text')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('se-save')));
    await t.tap(find.byKey(const Key('se-save')));
    await t.pumpAndSettle();
    expect(api.calls, isEmpty);
    expect(find.text('Обязательное поле'), findsWidgets);

    await _type(t, 'se-title', 'Монтаж розеток');
    await _type(t, 'se-summary', 'Описание услуги');
    await _type(t, 'se-price', '15 000');
    await _pick(t, 'se-category', 'Электрика');
    await _pick(t, 'se-city', 'Алматы');
    await _pick(t, 'se-partner', 'Мастер ТОО');
    await t.ensureVisible(find.byKey(const Key('se-attr-add')));
    await t.tap(find.byKey(const Key('se-attr-add')));
    await t.pump();
    await _type(t, 'se-attr-code-0', 'Bad Code');
    expect(find.byKey(const Key('se-attr-error-0')), findsOneWidget);
    await _type(t, 'se-attr-code-0', 'material');
    await _type(t, 'se-attr-value-0', 'медь');
    await t.ensureVisible(find.byKey(const Key('se-save')));
    await t.tap(find.byKey(const Key('se-save')));
    await t.pumpAndSettle();
    expect(api.calls, ['create', 'attrs:new-1']);
    final d = api.lastDraft!;
    expect(d.id, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    expect((d.partnerId, d.city, d.categoryId, d.priceFrom, d.durationMinutes), ('p1', 'almaty', 'c1', 15000, 60));
    expect(api.lastAttrs!.single.code, 'material');
    expect(find.byKey(const Key('se-title-text')), findsNothing); // popped after saving
  });

  testWidgets('edit: loads the detail, shows honest absences, saves with update and no partnerId', (t) async {
    final api = FakeEditor();
    await _pump(t, api);
    await t.tap(find.byKey(const Key('service-s1')));
    await t.pumpAndSettle();
    expect(api.calls, ['get:s1']);
    expect(find.byKey(const Key('se-partner-name')), findsOneWidget);
    // Frame 127:250774 draws no counters, warranty, translations or discard button.
    for (final key in ['se-image-count', 'se-warranty', 'se-translations', 'se-cancel']) {
      expect(find.byKey(Key(key)), findsNothing);
    }
    expect(find.byKey(const Key('se-delete-note')), findsOneWidget);
    expect(find.byKey(const Key('se-attr-code-0')), findsOneWidget);
    await _type(t, 'se-price', '20000');
    await t.ensureVisible(find.byKey(const Key('se-save')));
    await t.tap(find.byKey(const Key('se-save')));
    await t.pumpAndSettle();
    expect(api.calls, ['get:s1', 'update:s1']); // attributes unchanged -> not rewritten
    expect(api.lastDraft!.partnerId, isNull);
    expect(api.lastDraft!.priceFrom, 20000);
    // What the form no longer shows is sent back unchanged.
    final stored = api.detail('s1');
    expect(api.lastDraft!.titleKk, stored.titleKk);
    expect(api.lastDraft!.summaryEn, stored.summaryEn);
    expect(api.lastDraft!.warrantyMonths, stored.warrantyMonths);
  });

  testWidgets('schedule_locked conflict is explained and the form stays open', (t) async {
    final api = FakeEditor()..updateError = const ControlApiException(409, 'schedule_locked', 'c-1');
    await _pump(t, api);
    await t.tap(find.byKey(const Key('service-s1')));
    await t.pumpAndSettle();
    await _type(t, 'se-duration', '120');
    await t.ensureVisible(find.byKey(const Key('se-save')));
    await t.tap(find.byKey(const Key('se-save')));
    await t.pumpAndSettle();
    expect(find.textContaining('Длительность нельзя изменить'), findsOneWidget);
    expect(find.byKey(const Key('se-save')), findsOneWidget);
  });

  testWidgets('attribute failure after a stored service keeps the form and retries only the attributes', (t) async {
    final api = FakeEditor()..attrError = const ControlApiException(422, 'validation', null);
    await _pump(t, api);
    await t.tap(find.byKey(const Key('service-s1')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('se-attr-add')));
    await t.tap(find.byKey(const Key('se-attr-add')));
    await t.pump();
    await _type(t, 'se-attr-code-1', 'power');
    await _type(t, 'se-attr-value-1', '2 kW');
    await t.ensureVisible(find.byKey(const Key('se-save')));
    await t.tap(find.byKey(const Key('se-save')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('se-save-error')), findsOneWidget);
    api.attrError = null;
    await t.tap(find.byKey(const Key('se-save')));
    await t.pumpAndSettle();
    expect(api.calls, ['get:s1', 'update:s1', 'attrs:s1', 'attrs:s1']);
  });

  testWidgets('load failure shows Retry', (t) async {
    final api = FakeEditor()..getError = const ControlApiException(500, 'x', null);
    await _pump(t, api);
    await t.tap(find.byKey(const Key('service-s1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('se-error')), findsOneWidget);
    api.getError = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('se-title')), findsOneWidget);
  });

  testWidgets('without CATALOG_WRITE there is no add button and the form is read-only', (t) async {
    final access = ControlAccess(admin: FakeAdmin(perms: {'CLIENTS_READ'}));
    await access.load();
    await _pump(t, FakeEditor(), access: access);
    expect(find.byKey(const Key('cat-add-service')), findsNothing);
    await t.tap(find.byKey(const Key('service-s1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('se-readonly')), findsOneWidget);
    expect(find.byKey(const Key('se-save')), findsNothing);
  });

  testWidgets('Back with unsaved input asks first; stay keeps the form', (t) async {
    await _pump(t, FakeEditor());
    await t.tap(find.byKey(const Key('service-s1')));
    await t.pumpAndSettle();
    await _type(t, 'se-title', 'Другое');
    await t.tap(find.byKey(const Key('se-back')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
    await t.tap(find.byKey(const Key('unsaved-stay')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('se-title')), findsOneWidget);
    await t.tap(find.byKey(const Key('se-back')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('unsaved-discard')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('se-title')), findsNothing);
  });

  testWidgets('compact 360 dp renders without overflow', (t) async {
    await _pump(t, FakeEditor(), size: const Size(360, 780));
    await t.tap(find.byKey(const Key('service-s1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('se-title')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
