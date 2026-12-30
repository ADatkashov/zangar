import 'package:zangar_control/restrictions/restrictions_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/partners/partners_api.dart';
import 'package:zangar_control/ui/onboarding_screen.dart';
import 'package:zangar_control/ui/specialist_accounts_screen.dart';
import 'package:zangar_design/zangar_design.dart';

class FakePartners implements PartnersApi {
  var partnerItems = <Partner>[];
  var specialistItems = <Specialist>[];
  final verificationCalls = <String>[];
  final restrictionCalls = <String>[];

  @override
  Future<List<Partner>> partners() async => List.of(partnerItems);

  @override
  Future<List<Specialist>> specialists(String partnerId) async => List.of(specialistItems);

  var globalItems = [
    GlobalSpecialist(
      id: 'sp1',
      name: 'Жумабеков Айдос',
      partnerId: 'p1',
      partnerName: 'Мастер ТОО',
      linked: true,
      verified: true,
      createdAt: DateTime(2026, 12, 10, 10, 24),
      phone: '+7 701 345 67 89',
      specialtyRu: 'Сантехник',
      specialtyKk: 'Сантехник',
      specialtyEn: 'Plumber',
    ),
    GlobalSpecialist(
      id: 'sp2',
      name: 'Сарсенова Алия',
      partnerId: 'p1',
      partnerName: 'Мастер ТОО',
      restricted: true,
      createdAt: DateTime(2026, 12, 9, 15, 50),
      phone: '+7 707 112 33 44',
      specialtyRu: 'Мастер по ремонту',
      specialtyKk: 'Жөндеу шебері',
      specialtyEn: 'Repair master',
    ),
  ];

  @override
  Future<List<GlobalSpecialist>> controlSpecialists() async => List.of(globalItems);

  @override
  Future<List<ScheduleDay>> specialistSchedule(String specialistId) async => const [
        ScheduleDay(weekday: 1, start: '09:00', end: '18:00'),
        ScheduleDay(weekday: 3, start: '10:00', end: '19:00'),
      ];

  @override
  Future<void> setSpecialistVerified(String specialistId, bool verified) async {
    verificationCalls.add('$specialistId:$verified');
    specialistItems = [for (final sp in specialistItems) sp.id == specialistId ? sp.copyWith(verified: verified) : sp];
  }

  @override
  Future<void> setSpecialistRestricted(String specialistId, bool restricted, RestrictionTerms terms) async {
    restrictionCalls.add('$specialistId:$restricted');
    specialistItems = [for (final sp in specialistItems) sp.id == specialistId ? sp.copyWith(restricted: restricted) : sp];
  }

  @override
  Future<Specialist> linkSpecialist(String partnerId, String specialistId, String memberSubject) async {
    calls.add('link:$partnerId:$specialistId:$memberSubject');
    return Specialist(id: specialistId, name: '', linked: true);
  }

  Object? partnerError;
  final calls = <String>[];

  @override
  Future<Partner> createPartner({required String name, required String memberSubject}) async {
    calls.add('partner:$name:$memberSubject');
    if (partnerError != null) throw partnerError!;
    return Partner(id: 'p1', name: name);
  }

  @override
  Future<Specialist> createSpecialist(String partnerId, {required String name, String? memberSubject}) async {
    calls.add('specialist:$partnerId:$name:${memberSubject ?? ''}');
    return Specialist(id: 's${calls.length}', name: name, linked: (memberSubject ?? '').trim().isNotEmpty);
  }
}

Future<void> pump(WidgetTester t, FakePartners api, {Size size = const Size(400, 800), double textScale = 1}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: OnboardingScreen(api: api),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('empty fields are not sent', (t) async {
    final api = FakePartners();
    await pump(t, api);
    await t.tap(find.byKey(const Key('create-partner')));
    await t.pumpAndSettle();
    expect(find.text('Заполните обязательные поля.'), findsOneWidget);
    expect(api.calls, isEmpty);
  });

  testWidgets('partner is created, then specialists are added with and without an account', (t) async {
    final api = FakePartners();
    await pump(t, api);
    await t.enterText(find.byKey(const Key('partner-name')), 'Мастер Плюс');
    await t.enterText(find.byKey(const Key('partner-subject')), 'sub-1');
    await t.tap(find.byKey(const Key('create-partner')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('partner-created')), findsOneWidget);

    await t.enterText(find.byKey(const Key('specialist-name')), 'Ерлан');
    await t.tap(find.byKey(const Key('add-specialist')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('specialist-name')), 'Айдар');
    await t.enterText(find.byKey(const Key('specialist-subject')), 'sub-2');
    await t.tap(find.byKey(const Key('add-specialist')));
    await t.pumpAndSettle();

    expect(api.calls, ['partner:Мастер Плюс:sub-1', 'specialist:p1:Ерлан:', 'specialist:p1:Айдар:sub-2']);
    expect(find.text('Без аккаунта: войти пока не может'), findsOneWidget);
    expect(find.text('Может войти в приложение Pro'), findsOneWidget);
  });

  testWidgets('409 shows that the user already has a partner and creates nothing', (t) async {
    final api = FakePartners()..partnerError = const ControlApiException(409, 'member_already_linked');
    await pump(t, api);
    await t.enterText(find.byKey(const Key('partner-name')), 'A');
    await t.enterText(find.byKey(const Key('partner-subject')), 's');
    await t.tap(find.byKey(const Key('create-partner')));
    await t.pumpAndSettle();
    expect(find.text('Этот пользователь уже привязан к партнёру.'), findsOneWidget);
    expect(find.byKey(const Key('partner-created')), findsNothing);
  });

  testWidgets('fits 320 dp at 200 % text', (t) async {
    await pump(t, FakePartners(), size: const Size(320, 640), textScale: 2);
    expect(t.takeException(), isNull);
  });

  testWidgets('specialist verify and restrict actions call the control endpoints', (t) async {
    final api = FakePartners()
      ..partnerItems = [const Partner(id: 'p1', name: 'Мастер ТОО')]
      ..specialistItems = [const Specialist(id: 's1', name: 'Ерлан', linked: true)];
    await pumpSpecialists(t, api);
    await t.tap(find.text('Мастер ТОО'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('verify-s1')), findsOneWidget);
    expect(find.textContaining('Не проверен'), findsOneWidget);

    await t.tap(find.byKey(const Key('verify-s1')));
    await t.pumpAndSettle();
    expect(api.verificationCalls, ['s1:true']);
    expect(find.textContaining('Проверен'), findsWidgets);

    // Restricting and lifting both require a reason; cancelling sends nothing.
    await t.tap(find.byKey(const Key('restrict-s1')));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('trust-confirm'))).onPressed, isNull);
    await t.tap(find.text('Отмена'));
    await t.pumpAndSettle();
    expect(api.restrictionCalls, isEmpty);

    Future<void> confirm(String reason) async {
      await t.tap(find.byKey(const Key('restrict-s1')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('trust-reason')), reason);
      await t.pump();
      await t.tap(find.byKey(const Key('trust-confirm')));
      await t.pumpAndSettle();
    }

    await confirm('проверка');
    expect(api.restrictionCalls, ['s1:true']);
    expect(find.textContaining('Ограничен'), findsOneWidget);
    await confirm('проверен');
    expect(api.restrictionCalls, ['s1:true', 's1:false']);
  });
}

Future<void> pumpSpecialists(WidgetTester t, FakePartners api) async {
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: SpecialistAccountsScreen(api: api),
  ));
  await t.pumpAndSettle();
}
