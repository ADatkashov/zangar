import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/app.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/services/services_api.dart';
import 'package:zangar_business/ui/employee_orders_screen.dart';
import 'package:zangar_business/ui/specialist_form.dart' show SpecialistFormScreen;

import 'order_fixtures.dart' show FakeApi;
import 'service_fixtures.dart' show FakeServices;

const _person = Specialist(id: 'sp1', name: 'Ерлан', linked: true, active: true, phone: '+77001234567', specialtyRu: 'Сантехник');

Future<void> _pump(WidgetTester t, Widget screen, {Size size = const Size(400, 1400)}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: businessLightTheme(),
      home: Scaffold(
        body: Builder(
          builder: (c) => TextButton(
            onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => screen)),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

class _NoCategories extends FakeServices {
  _NoCategories() : super(const []);
  @override
  Future<List<ServiceCategory>> categories() async => throw Exception('down');
}

TextField _field(WidgetTester t, String key) => t.widget<TextField>(find.byKey(Key(key)));

Future<void> _save(WidgetTester t) async {
  await t.ensureVisible(find.byKey(const Key('specialist-save')));
  await t.tap(find.byKey(const Key('specialist-save')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('the Pro toggle of the add form sends an invite to a normalized +7 number', (t) async {
    final api = FakeApi([]);
    await _pump(t, SpecialistFormScreen(api: api, services: FakeServices(const [])));
    expect(_field(t, 'specialist-phone').controller!.text, '+7 ');
    await t.ensureVisible(find.byKey(const Key('specialist-invite-toggle')));
    await t.tap(find.byKey(const Key('specialist-invite-toggle')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('specialist-name')), 'Нурлан');
    await _save(t);
    expect(find.text('Укажите номер телефона'), findsOneWidget);
    await t.enterText(find.byKey(const Key('specialist-phone')), '+7 701');
    await _save(t);
    expect(find.textContaining('Проверьте номер'), findsOneWidget);
    expect(api.calls, isEmpty);
    await t.enterText(find.byKey(const Key('specialist-phone')), '+7 (701) 123-45-67');
    await _save(t);
    expect(api.calls, contains('inviteSpecialist:+77011234567'));
  });

  testWidgets('add: the employment and shift switches are written right after the specialist', (t) async {
    final api = FakeApi([]);
    await _pump(t, SpecialistFormScreen(api: api, services: FakeServices(const [])));
    expect(find.text('Сотрудник компании'), findsOneWidget);
    expect(find.text('Можно назначать заказы'), findsOneWidget);
    await t.enterText(find.byKey(const Key('specialist-name')), 'Нурлан');
    await t.tap(find.byKey(const Key('specialist-available')));
    await t.pumpAndSettle();
    await _save(t);
    final added = api.team.last;
    expect(api.calls, containsAllInOrder(['addSpecialist:Нурлан', 'updateSpecialist:${added.id}:Нурлан:true:false']));
    expect(added.available, isFalse);
  });

  testWidgets('add: untouched switches need no second write', (t) async {
    final api = FakeApi([]);
    await _pump(t, SpecialistFormScreen(api: api, services: FakeServices(const [])));
    await t.enterText(find.byKey(const Key('specialist-name')), 'Нурлан');
    await _save(t);
    expect(api.calls.where((call) => call.startsWith('updateSpecialist')), isEmpty);
  });

  testWidgets('add: a failed status write is reported and the form closes, so nobody is added twice', (t) async {
    final api = FakeApi([])..updateError = Exception('down');
    await _pump(t, SpecialistFormScreen(api: api, services: FakeServices(const [])));
    await t.enterText(find.byKey(const Key('specialist-name')), 'Нурлан');
    await t.tap(find.byKey(const Key('specialist-active')));
    await t.pumpAndSettle();
    expect(t.widget<SwitchListTile>(find.byKey(const Key('specialist-available'))).onChanged, isNull);
    await _save(t);
    expect(find.byType(SpecialistFormScreen), findsNothing);
    expect(find.textContaining('статус не сохранён'), findsOneWidget);
    expect(api.calls.where((call) => call.startsWith('addSpecialist')), hasLength(1));
  });

  testWidgets('add: an invitation takes no employment or shift switches', (t) async {
    await _pump(t, SpecialistFormScreen(api: FakeApi([]), services: FakeServices(const [])));
    await t.tap(find.byKey(const Key('specialist-invite-toggle')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('specialist-active')), findsNothing);
    expect(find.byKey(const Key('specialist-available')), findsNothing);
  });

  testWidgets('add: an untouched +7 is no phone; a picked category fills the specialization', (t) async {
    final api = FakeApi([]);
    await _pump(t, SpecialistFormScreen(api: api, services: FakeServices(const [])));
    await t.enterText(find.byKey(const Key('specialist-name')), 'Нурлан');
    await t.tap(find.byKey(const Key('specialist-specialty-menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('specialty-option-c1')));
    await t.pumpAndSettle();
    expect(_field(t, 'specialist-specialty').controller!.text, 'Электрика');
    await _save(t);
    expect(api.team.last.phone, isNull);
    expect(api.team.last.specialtyRu, 'Электрика');
  });

  testWidgets('edit: the stored phone is locked, a free-text specialization is kept', (t) async {
    final api = FakeApi([], team: const [_person]);
    await _pump(t, SpecialistFormScreen(api: api, services: FakeServices(const []), existing: _person));
    expect(_field(t, 'specialist-phone').readOnly, isTrue);
    expect(find.byKey(const Key('specialist-phone-lock')), findsOneWidget);
    expect(_field(t, 'specialist-specialty').controller!.text, 'Сантехник');
    await _save(t);
    expect(api.calls, contains('updateSpecialist:sp1:Ерлан:true:true'));
  });

  testWidgets('edit without a stored phone stays editable; no drop-down when categories fail', (t) async {
    const bare = Specialist(id: 'sp1', name: 'Ерлан', linked: false, active: true);
    await _pump(t, SpecialistFormScreen(api: FakeApi([], team: const [bare]), services: _NoCategories(), existing: bare));
    expect(_field(t, 'specialist-phone').readOnly, isFalse);
    expect(find.byKey(const Key('specialist-phone-lock')), findsNothing);
    expect(find.byKey(const Key('specialist-specialty-menu')), findsNothing);
  });

  testWidgets('employee orders: price only when the server sent one, status marker, fits 360 dp', (t) async {
    Order job(String id, {int? price}) => Order(
      id: id,
      status: OrderStatus.assigned,
      serviceTitle: 'Прочистка канализации',
      slot: DateTime(2026, 12, 16, 15),
      slotMinutes: 120,
      street: 'ул. Розыбакиева, 201',
      apartment: '45',
      version: 1,
      specialistId: 'sp1',
      orderNumber: 'ZB-100021',
      priceType: price == null ? 'negotiable' : 'fixed',
      priceFrom: price,
    );
    final api = FakeApi([job('a', price: 1250000), job('b')], team: const [_person]);
    await _pump(t, EmployeeOrdersScreen(api: api, specialist: _person), size: const Size(360, 1400));
    expect(find.byKey(const Key('employee-order-price-a')), findsOneWidget);
    expect(find.byKey(const Key('employee-order-price-b')), findsNothing);
    expect(find.text('Мастер назначен'), findsNWidgets(2));
    // The row is one line: the day and the price; no address, slot range, counts or refresh button.
    expect(find.text('16 дек, ср'), findsOneWidget);
    expect(find.textContaining('16 дек, ср · '), findsOneWidget);
    expect(find.textContaining('Розыбакиева'), findsNothing);
    expect(find.textContaining('17:00'), findsNothing);
    expect(find.text('Все'), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsNothing);
    final reads = api.listCalls;
    await t.fling(find.byType(RefreshIndicator), const Offset(0, 400), 1000);
    await t.pumpAndSettle();
    expect(api.listCalls, reads + 1);
    expect(t.takeException(), isNull);
  });
}
