import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/onboarding/onboarding_api.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_business/shell/company_profile.dart';
import 'package:zangar_business/shell/profile_screen.dart';
import 'package:zangar_design/zangar_design.dart';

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

OnboardingApi _api({bool failSetup = false}) => OnboardingApi(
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

Future<void> _pumpProfile(
  WidgetTester t,
  Future<CompanyProfile> Function(String lang) loader, {
  Size size = const Size(400, 900),
  double textScale = 1,
  String lang = 'ru',
  Brightness brightness = Brightness.light,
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
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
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
    'company hub shows the server profile read-only and keeps the settings below it',
    (t) async {
      await _pumpProfile(t, (_) async => _profile());

      expect(find.byKey(const Key('company-hub')), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const Key('company-trade-name'))).data,
        'Fixture Almaty',
      );
      expect(
        t.widget<Text>(find.byKey(const Key('company-legal-name'))).data,
        'ТОО «Fixture Services»',
      );
      expect(find.text('Активна'), findsOneWidget);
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
      // The existing account/settings UI is still there below the hub.
      expect(find.byKey(const Key('account')), findsOneWidget);
      await t.scrollUntilVisible(
        find.byKey(const Key('sign-out')),
        120,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('profile')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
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
      },
    );
  }
}
