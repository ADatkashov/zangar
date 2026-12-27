import 'package:flutter/services.dart' show PlatformException;
import 'package:zangar_control/ui/marketing/banner_form.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/marketing/banners_api.dart';
import 'package:zangar_control/ui/marketing_screen.dart';
import 'package:zangar_design/zangar_design.dart';

class FakeBanners implements BannersApi {
  var items = <ControlBanner>[
    const ControlBanner(
      id: 'b1',
      titleRu: 'Домашние услуги',
      titleKk: 'Үй қызметтері',
      titleEn: 'Home services',
      subtitleRu: 'Проверенные мастера',
      subtitleKk: 'Тексерілген шеберлер',
      subtitleEn: 'Verified masters',
      ctaRu: 'Заказать',
      ctaKk: 'Тапсырыс беру',
      ctaEn: 'Order',
      actionType: 'catalog',
      hasImage: true,
      sortOrder: 10,
    ),
    const ControlBanner(
      id: 'b2',
      titleRu: 'Скидка на первый заказ',
      titleKk: 'Алғашқы тапсырысқа жеңілдік',
      titleEn: 'First order discount',
      subtitleRu: 'Для новых клиентов',
      ctaRu: 'Подробнее',
      ctaKk: 'Толығырақ',
      ctaEn: 'Details',
      actionType: 'category',
      actionTarget: 'c1',
      sortOrder: 20,
      active: false,
      cities: 'almaty',
    ),
  ];
  final saved = <ControlBanner>[];

  @override
  Future<List<ControlBanner>> banners() async => List.of(items);

  @override
  Future<BannerImageUpload> requestBannerImage(String id, {required String contentType, required int sizeBytes}) async =>
      const BannerImageUpload(uploadUrl: 'https://storage.test/put/banner', revision: 'abcdef012345');

  @override
  Future<void> confirmBannerImage(String id, {required String contentType, required int sizeBytes, required String revision}) async {}

  @override
  Future<void> putBannerImageBytes(String uploadUrl, List<int> bytes, String contentType) async {}

  @override
  Future<ControlBanner> saveBanner(ControlBanner banner) async {
    saved.add(banner);
    if (banner.id.isEmpty) {
      items = [...items, banner];
    } else {
      items = [for (final b in items) b.id == banner.id ? banner : b];
    }
    return banner;
  }
}

Future<void> _pump(WidgetTester t, FakeBanners api, {Widget? home}) async {
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home ?? MarketingScreen(api: api),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('banners list: KPI, search, create via sheet', (t) async {
    final api = FakeBanners();
    await _pump(t, api);
    expect(find.byKey(const Key('kpi-mkt-total')), findsOneWidget);
    expect(find.byKey(const Key('banner-b1')), findsOneWidget);
    expect(find.byKey(const Key('banner-b2')), findsOneWidget);

    await t.enterText(find.byKey(const Key('mkt-search')), 'скидка');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('banner-b2')), findsOneWidget);
    expect(find.byKey(const Key('banner-b1')), findsNothing);

    await t.enterText(find.byKey(const Key('mkt-search')), '');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('mkt-create')));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(find.byKey(const Key('mkt-save'))).onPressed, isNull);
    await t.enterText(find.byKey(const Key('mkt-f-title-ru')), 'Новая акция');
    await t.enterText(find.byKey(const Key('mkt-f-title-kk')), 'Жаңа науқан');
    await t.enterText(find.byKey(const Key('mkt-f-title-en')), 'New promo');
    await t.enterText(find.byKey(const Key('mkt-f-cta-ru')), 'Открыть');
    await t.enterText(find.byKey(const Key('mkt-f-cta-kk')), 'Ашу');
    await t.enterText(find.byKey(const Key('mkt-f-cta-en')), 'Open');
    await t.pump();
    for (final pair in [('sort','2147483648'), ('sort','bad'), ('cities','a,')]) {
      final field = find.byKey(Key('mkt-f-${pair.$1}'));
      await t.enterText(field, pair.$2);
      await t.pump();
      expect(t.widget<FilledButton>(find.byKey(const Key('mkt-save'))).onPressed, isNull);
      await t.enterText(field, pair.$1 == 'sort' ? '12' : 'almaty, astana');
    }
    await t.ensureVisible(find.byKey(const Key('mkt-save')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('mkt-save')));
    await t.pumpAndSettle();
    expect(api.saved.length, 1);
    expect(api.saved.single.titleRu, 'Новая акция');
    expect(api.saved.single.sortOrder, 12);
    expect(api.saved.single.actionType, 'catalog');
  });

  testWidgets('existing banner sheet offers the image upload step', (t) async {
    await _pump(t, FakeBanners());
    await t.tap(find.byKey(const Key('banner-b1')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('mkt-image-btn')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('mkt-image-btn')), findsOneWidget);
  });

  testWidgets('gallery denial allows retry and cancellation', (t) async {
    final api = FakeBanners();
    var attempts = 0;
    await _pump(t, api, home: Scaffold(body: BannerForm(
      api: api,
      banner: api.items.first,
      pickImage: () async {
        if (++attempts == 1) throw PlatformException(code: 'photo_access_denied');
        return null;
      },
    )));
    final upload = find.byKey(const Key('mkt-image-btn'));
    await t.ensureVisible(upload);
    await t.pumpAndSettle();
    await t.tap(upload);
    await t.pumpAndSettle();
    expect(attempts, 1);
    expect(find.text('Не удалось выполнить действие'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await t.tap(upload);
    await t.pumpAndSettle();
    expect(attempts, 2);
    expect(find.byType(SnackBar), findsNothing);
    expect(t.widget<OutlinedButton>(upload).onPressed, isNotNull);
  });

  testWidgets('empty banners list shows the empty state', (t) async {
    final api = FakeBanners()..items = [];
    await _pump(t, api);
    expect(find.byKey(const Key('mkt-empty')), findsOneWidget);
  });
}
