import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/onboarding/onboarding_api.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_business/shell/company_edit_screen.dart';
import 'package:zangar_business/shell/company_profile.dart';
import 'package:zangar_business/shell/profile_screen.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

const _application = {
  'id': 'app-1',
  'status': 'ACTIVE',
  'company': {
    'legalForm': 'LLP',
    'registrationNumber': '123456789012',
    'officialName': 'ТОО «Fixture Services»',
    'sector': 'home-services',
  },
  'profile': {
    'tradeName': 'Fixture Almaty',
    'description': 'Сантехника и электрика',
    'city': 'almaty',
    'address': 'ул. Fixture, 12',
    'phone': '+77010000000',
    'whatsapp': '+77010000001',
  },
  'hasLogo': false,
  'corrections': [],
};

class _NoTransport implements PushTransport {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _setup = {
  'cities': [
    {
      'slug': 'almaty',
      'nameRu': 'Алматы',
      'nameKk': 'Алматы',
      'nameEn': 'Almaty',
    },
  ],
  'sectors': [
    {
      'slug': 'home-services',
      'nameRu': 'Бытовые услуги',
      'nameKk': 'Тұрмыстық қызметтер',
      'nameEn': 'Home services',
    },
  ],
  'policy': {
    'version': 'dev-fixture-1',
    'termsUrl': null,
    'privacyUrl': null,
    'testOnly': true,
  },
};

const _partnerProfile = {
  'tradeName': 'Fixture Almaty',
  'legalName': 'ТОО «Fixture Services»',
  'city': 'almaty',
  'sector': 'home-services',
  'description': 'Сантехника и электрика',
  'address': 'ул. Fixture, 12',
  'phone': '+77010000000',
  'whatsapp': '+77010000001',
  'status': 'ACTIVE',
};

OnboardingApi _api({bool failSetup = false, bool failPartnerProfile = false}) => OnboardingApi(
  baseUrl: 'https://onboarding.test',
  send: (build) async {
    final path = build().url.path;
    if (path.endsWith('/setup')) {
      return failSetup
          ? http.Response.bytes(
              utf8.encode(jsonEncode({'code': 'unavailable'})),
              503,
            )
          : http.Response.bytes(utf8.encode(jsonEncode(_setup)), 200);
    }
    if (path.endsWith('/partner/profile')) {
      return failPartnerProfile
          ? http.Response.bytes(utf8.encode(jsonEncode({'code': 'not_found'})), 404)
          : http.Response.bytes(utf8.encode(jsonEncode(_partnerProfile)), 200);
    }
    return http.Response.bytes(utf8.encode(jsonEncode(_application)), 200);
  },
);

CompanyProfile _profile() => const CompanyProfile(
  tradeName: 'Fixture Almaty',
  legalName: 'ТОО «Fixture Services»',
  city: 'Алматы',
  sector: 'Бытовые услуги',
  description: 'Сантехника и электрика',
  address: 'ул. Fixture, 12',
  phone: '+77010000000',
  whatsapp: '+77010000001',
  status: 'ACTIVE',
);

Future<void> _open(WidgetTester t, String key) async {
  await t.scrollUntilVisible(find.byKey(Key(key)), 100, scrollable: find.byType(Scrollable).first);
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> _pumpProfile(
  WidgetTester t,
  Future<CompanyProfile> Function(String lang) loader, {
  Size size = const Size(400, 900),
  double textScale = 1,
  String lang = 'ru',
  Brightness brightness = Brightness.light,
  Future<bool> Function(CompanyProfile profile)? onEditCompany,
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      darkTheme: zangarDarkTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      localeResolutionCallback: (l, supported) => supported.firstWhere(
        (s) => s.languageCode == l?.languageCode,
        orElse: () => const Locale('ru'),
      ),
      home: ProfileScreen(
        settings: AppSettings(),
        onSignOut: () {},
        companyLoader: loader,
        onEditCompany: onEditCompany,
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  test('loadCompanyProfile falls back to the application when the partner profile endpoint is absent', () async {
    final profile = await loadCompanyProfile(_api(failPartnerProfile: true), 'ru');
    expect(profile.tradeName, 'Fixture Almaty');
    expect(profile.citySlug, 'almaty');
  });

  testWidgets('company hub: offers and news row appears only with push and opens the consent screen', (t) async {
    await _pumpProfile(t, (_) async => _profile());
    expect(find.byKey(const Key('open-marketing-consent')), findsNothing);
    await t.pumpWidget(const SizedBox());
    final paths = <String>[];
    PushService.active = PushService(
      app: PushApp.business,
      transport: _NoTransport(),
      storage: MemoryPushStorage(),
      locale: () => 'ru',
      enabled: false,
      api: PushApi(
        baseUrl: 'https://api.test',
        send: (build) async {
          paths.add(build().url.path);
          return http.Response('{"push":false,"quietStartMinute":1260,"quietEndMinute":540,"maxPerWeek":3}', 200);
        },
      ),
    );
    addTearDown(() => PushService.active = null);
    await _pumpProfile(t, (_) async => _profile());
    await _open(t, 'open-app-settings');
    final row = find.byKey(const Key('open-marketing-consent'));
    await t.scrollUntilVisible(row, 200, scrollable: find.descendant(of: find.byKey(const Key('app-settings')), matching: find.byType(Scrollable)).first);
    await t.ensureVisible(row);
    await t.pumpAndSettle();
    await t.tap(row);
    await t.pumpAndSettle();
    expect(t.widget<SwitchListTile>(find.byKey(const Key('marketing-push-switch'))).value, isFalse);
    expect(paths, ['/api/v1/partner/marketing/consent']);
  });

  testWidgets('company hub: the edit button opens the callback with the loaded profile', (t) async {
    CompanyProfile? opened;
    await _pumpProfile(
      t,
      (_) async => _profile(),
      onEditCompany: (profile) async {
        opened = profile;
        return false;
      },
    );
    await _open(t, 'company-hub');
    expect(find.byKey(const Key('company-edit-blocked')), findsNothing);
    await t.ensureVisible(find.byKey(const Key('company-edit')));
    await t.tap(find.byKey(const Key('company-edit')));
    await t.pumpAndSettle();
    expect(opened?.tradeName, 'Fixture Almaty');
  });

  testWidgets('company edit screen saves the editable fields only', (t) async {
    String? putPath;
    Map<String, dynamic>? putBody;
    final api = OnboardingApi(
      baseUrl: 'https://onboarding.test',
      send: (build) async {
        final request = build();
        final path = request.url.path;
        if (path.endsWith('/setup')) {
          return http.Response.bytes(utf8.encode(jsonEncode(_setup)), 200);
        }
        if (request.method == 'GET') {
          return http.Response.bytes(utf8.encode(jsonEncode(_application)), 200);
        }
        putPath = path;
        putBody = jsonDecode(utf8.decode((request as http.Request).bodyBytes)) as Map<String, dynamic>;
        return http.Response.bytes(utf8.encode(jsonEncode(_partnerProfile)), 200);
      },
    );
    t.view.physicalSize = const Size(400, 1000) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    await t.pumpWidget(
      MaterialApp(
        theme: zangarLightTheme(),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: CompanyEditScreen(
          api: api,
          initial: const CompanyProfile(
            tradeName: 'Fixture Almaty',
            sector: 'Бытовые услуги',
            description: 'Сантехника и электрика',
            address: 'ул. Fixture, 12',
            phone: '+77010000000',
            whatsapp: '+77010000001',
            status: 'ACTIVE',
            citySlug: 'almaty',
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    // BZ-V3-131: the registration number is not on the form (it is on «Компания») and is never sent back.
    expect(find.text('123456789012'), findsNothing);
    // The frame draws the activity type (the read-only sector), not the description.
    expect(find.descendant(of: find.byKey(const Key('company-sector')), matching: find.text('Бытовые услуги')), findsOneWidget);
    expect(find.byKey(const Key('company-description')), findsNothing);
    expect(find.text('Сантехника и электрика'), findsNothing);
    await t.enterText(find.byKey(const Key('company-trade-name')), 'Новое название');
    await t.scrollUntilVisible(find.byKey(const Key('company-save')), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byKey(const Key('company-save'))); // the shorter form (no built-in counters) leaves the button at the edge
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('company-save')));
    await t.pumpAndSettle();
    expect(putPath, '/api/v1/partner/profile');
    expect(putBody?['tradeName'], 'Новое название');
    expect(putBody?['city'], 'almaty');
    expect(putBody?['description'], 'Сантехника и электрика'); // required by the server, sent back unchanged
    expect(putBody!.containsKey('legalName'), isFalse); // legal identity is never sent
    expect(putBody!.containsKey('registrationNumber'), isFalse);
    expect(putBody!.containsKey('sector'), isFalse);
  });

  test('loadCompanyProfile reads the application and resolves city/sector slugs via setup', () async {
    final profile = await loadCompanyProfile(_api(), 'kk');
    expect(profile.tradeName, 'Fixture Almaty');
    expect(profile.legalName, 'ТОО «Fixture Services»');
    expect(profile.city, 'Алматы');
    expect(profile.sector, 'Тұрмыстық қызметтер');
    expect(profile.description, 'Сантехника и электрика');
    expect(profile.address, 'ул. Fixture, 12');
    expect(profile.phone, '+77010000000');
    expect(profile.whatsapp, '+77010000001');
    expect(profile.status, 'ACTIVE');
    expect(profile.registration, (labelKey: 'companyBin', number: '123456789012'));
  });

  test(
    'loadCompanyProfile keeps the stored slugs when setup cannot be loaded',
    () async {
      final profile = await loadCompanyProfile(_api(failSetup: true), 'ru');
      expect(profile.city, 'almaty');
      expect(profile.sector, 'home-services');
      expect(profile.tradeName, 'Fixture Almaty');
    },
  );

  test('CompanyProfile.fromApplication tolerates missing sections', () {
    final profile = CompanyProfile.fromApplication(const {'status': 'ACTIVE'});
    expect(profile.isEmpty, isFalse); // status alone is not empty
    expect(profile.tradeName, isNull);
    expect(profile.city, isNull);
    final blank = CompanyProfile.fromApplication(const {});
    expect(blank.isEmpty, isTrue);
  });

  testWidgets(
    'company hub opens the read-only company screen and keeps the settings behind the header',
    (t) async {
      await _pumpProfile(t, (_) async => _profile());

      expect(find.byKey(const Key('company-hub')), findsOneWidget);
      await _open(t, 'company-hub');
      expect(
        t.widget<Text>(find.byKey(const Key('company-trade-name'))).data,
        'Fixture Almaty',
      );
      expect(
        t.widget<Text>(find.byKey(const Key('company-legal-name'))).data,
        'ТОО «Fixture Services»',
      );
      expect(find.text('Проверена'), findsOneWidget);
      for (final value in [
        'Алматы',
        'Бытовые услуги',
        'Сантехника и электрика',
        'ул. Fixture, 12',
        '+77010000000',
        '+77010000001',
      ]) {
        expect(find.text(value), findsOneWidget, reason: value);
      }
      expect(find.byKey(const Key('company-edit-blocked')), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await _open(t, 'open-app-settings');
      expect(find.byKey(const Key('theme-dark')), findsOneWidget);
      expect(find.byKey(const Key('sign-out')), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'company hub: a failed load offers a retry, then the profile appears',
    (t) async {
      var calls = 0;
      await _pumpProfile(t, (_) async {
        calls++;
        if (calls == 1) throw StateError('offline');
        return _profile();
      });

      expect(find.byKey(const Key('company-error')), findsOneWidget);
      expect(find.byKey(const Key('company-hub')), findsNothing);
      await t.scrollUntilVisible(
        find.byKey(const Key('company-retry')),
        100,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('profile')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.tap(find.byKey(const Key('company-retry')));
      await t.pumpAndSettle();
      expect(calls, 2);
      expect(find.byKey(const Key('company-hub')), findsOneWidget);
    },
  );

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets(
      '$lang, dark, 320dp at 200% text: company hub lays out without overflow',
      (t) async {
        await _pumpProfile(
          t,
          (_) async => _profile(),
          size: const Size(320, 640),
          textScale: 2,
          lang: lang,
          brightness: Brightness.dark,
        );
        expect(
          find.byKey(const Key('company-hub')),
          findsOneWidget,
          reason: lang,
        );
        expect(t.takeException(), isNull, reason: lang);
        for (final screen in ['company-hub', 'open-app-settings']) {
          await _open(t, screen);
          expect(t.takeException(), isNull, reason: '$lang $screen');
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
        }
      },
    );
  }
}
