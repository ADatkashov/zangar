import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/onboarding/onboarding_api.dart';
import 'package:zangar_business/shell/company_edit_screen.dart';
import 'package:zangar_business/shell/company_profile.dart';
import 'package:zangar_business/ui/service_photos.dart';
import 'package:zangar_design/zangar_design.dart';

final _png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3]);

class _Picker implements ServicePhotoPicker {
  @override
  Future<PickedServicePhoto?> pick() async => PickedServicePhoto(_png, 'image/png');
}

class _Uploader implements ServicePhotoUploader {
  final urls = <String>[];
  @override
  Future<void> put(String url, Uint8List bytes, String contentType) async => urls.add(url);
}

Future<void> _pump(WidgetTester t, {required bool? hasLogo, required OnboardingApi api, _Uploader? uploader, VoidCallback? onChanged, String lang = 'ru'}) async {
  t.view.physicalSize = const Size(390, 1000) * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    localeResolutionCallback: (l, supported) => Locale(l?.languageCode ?? 'ru'),
    home: CompanyEditScreen(
      api: api,
      initial: CompanyProfile(tradeName: 'Мастер Дом', citySlug: 'almaty', hasLogo: hasLogo),
      logoPicker: _Picker(),
      logoUploader: uploader ?? _Uploader(),
      onLogoChanged: onChanged,
    ),
  ));
  await t.pumpAndSettle();
}

OnboardingApi _api(List<String> calls, {bool storage = true}) => OnboardingApi(
  baseUrl: 'https://api.test',
  send: (build) async {
    final request = build() as http.Request;
    final path = request.url.path;
    if (path.endsWith('/setup')) return http.Response('{"cities":[]}', 200);
    calls.add('${request.method} $path ${request.body}');
    if (!storage) return http.Response('{"code":"storage_not_configured"}', 503);
    if (path.endsWith('/confirm')) return http.Response('', 204);
    return http.Response.bytes(utf8.encode('{"uploadUrl":"https://storage.test/u","revision":"0123456789ab"}'), 200);
  },
);

void main() {
  testWidgets('the logo row uploads in two steps and then offers to replace', (t) async {
    final calls = <String>[];
    final uploader = _Uploader();
    var changed = 0;
    await _pump(t, hasLogo: false, api: _api(calls), uploader: uploader, onChanged: () => changed++);
    final row = find.byKey(const Key('company-logo'));
    expect(find.descendant(of: row, matching: find.text('Добавить')), findsOneWidget);
    await t.ensureVisible(row);
    await t.tap(row);
    await t.pumpAndSettle();
    expect(calls, [
      'POST /api/v1/partner/profile/logo {"contentType":"image/png","sizeBytes":11}',
      'POST /api/v1/partner/profile/logo/confirm {"contentType":"image/png","sizeBytes":11,"revision":"0123456789ab"}',
    ]);
    expect(uploader.urls, ['https://storage.test/u']);
    expect(changed, 1);
    expect(find.descendant(of: row, matching: find.text('Заменить')), findsOneWidget);
    expect(find.text('Логотип сохранён'), findsOneWidget);
  });

  for (final (lang, message) in [
    ('ru', 'Загрузка логотипа пока недоступна: хранилище фото не подключено.'),
    ('kk', 'Логотипті жүктеу әзірге қолжетімсіз: фото қоймасы қосылмаған.'),
    ('en', 'Logo upload is not available yet: photo storage is not connected.'),
  ]) {
    testWidgets('$lang: says that photo storage is not connected', (t) async {
      var changed = 0;
      await _pump(t, hasLogo: true, api: _api([], storage: false), onChanged: () => changed++, lang: lang);
      await t.ensureVisible(find.byKey(const Key('company-logo')));
      await t.tap(find.byKey(const Key('company-logo')));
      await t.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      expect(changed, 0);
    });
  }

  testWidgets('no logo row when the server offers no logo upload', (t) async {
    await _pump(t, hasLogo: null, api: _api([]));
    expect(find.byKey(const Key('company-logo')), findsNothing);
  });
}
