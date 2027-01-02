import 'package:zangar_control/restrictions/restrictions_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/ui/business_screen.dart';
import 'package:zangar_design/zangar_design.dart';

class FakeCompanies implements PartnersApi {
  var items = <Partner>[];
  var team = <Specialist>[];
  Object? listError;

  @override
  Future<List<Partner>> partners() async {
    if (listError != null) throw listError!;
    return List.of(items);
  }

  @override
  Future<List<Specialist>> specialists(String partnerId) async => List.of(team);

  @override
  Future<List<GlobalSpecialist>> controlSpecialists() async => [];

  @override
  Future<List<ScheduleDay>> specialistSchedule(String specialistId) async => [];

  @override
  Future<Specialist> linkSpecialist(String partnerId, String specialistId, String memberSubject) => throw UnimplementedError();

  @override
  Future<Partner> createPartner({required String name, required String memberSubject}) => throw UnimplementedError();

  @override
  Future<Specialist> createSpecialist(String partnerId, {required String name, String? memberSubject}) => throw UnimplementedError();

  @override
  Future<void> setSpecialistVerified(String specialistId, bool verified) async {}

  @override
  Future<void> setSpecialistRestricted(String specialistId, bool restricted, RestrictionTerms terms) async {}
}

Future<void> _pump(WidgetTester t, FakeCompanies api) async {
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: BusinessScreen(partners: api),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('companies list: KPI totals, search filters by name, row opens facts with specialists', (t) async {
    final now = CityTime.now();
    final api = FakeCompanies()
      ..items = [
        Partner(id: 'p1', name: 'Мастер ТОО', tradeName: 'Master', city: 'almaty', createdAt: now.subtract(const Duration(days: 2)), servicesCount: 4, ordersCount: 12, specialistsCount: 3),
        Partner(id: 'p2', name: 'CleanHome', createdAt: now.subtract(const Duration(days: 40))),
      ]
      ..team = [const Specialist(id: 's1', name: 'Ерлан', linked: true)];
    await _pump(t, api);
    expect(find.byKey(const Key('kpi-biz-total')), findsOneWidget);
    expect(find.byKey(const Key('company-p1')), findsOneWidget);
    expect(find.byKey(const Key('company-p2')), findsOneWidget);

    await t.enterText(find.byKey(const Key('companies-search')), 'clean');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('company-p2')), findsOneWidget);
    expect(find.byKey(const Key('company-p1')), findsNothing);

    await t.enterText(find.byKey(const Key('companies-search')), '');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('company-p1')));
    await t.pumpAndSettle();
    // Phone (127:252077): rows and the team, no «about» card or charts.
    expect(find.text('О компании'), findsNothing);
    expect(find.byKey(const Key('company-member-s1')), findsOneWidget);
    expect(find.text('Ерлан'), findsOneWidget);
  });

  testWidgets('empty list shows the empty state', (t) async {
    await _pump(t, FakeCompanies());
    expect(find.byKey(const Key('companies-empty')), findsOneWidget);
  });
}
