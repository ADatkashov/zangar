import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/admin/admin_api.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/home/home_models.dart';
import 'package:zangar_control/marketing/banners_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_design/zangar_design.dart';

import 'marketing_test.dart' show FakeBanners;
import 'onboarding_test.dart' show FakePartners;
import 'shell_test.dart' show tab;
import 'support/home_fakes.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

const _list = 'home-blocks';

Future<void> _openTab(WidgetTester t, String name) async {
  await t.ensureVisible(find.byKey(Key('home-tab-$name')));
  await t.tap(find.byKey(Key('home-tab-$name')));
  await t.pumpAndSettle();
}

Future<void> _type(WidgetTester t, String form, String key, String text) async {
  await reveal(t, form, find.byKey(Key(key)));
  await t.enterText(find.byKey(Key(key)), text);
  await t.pumpAndSettle();
}

VoidCallback? _action(WidgetTester t, String key) => t.widget<FilledButton>(find.byKey(Key(key))).onPressed;

void main() {
  testWidgets('reorder, switch and card count are saved in one payload', (t) async {
    final api = FakeHomeApi();
    await pumpHome(t, homeScreen(api));
    expect(_action(t, 'home-save'), isNull);
    await tapIn(t, _list, find.byKey(const Key('home-down-banners')));
    await tapIn(t, _list, find.byKey(const Key('home-enabled-banners')));
    await tapIn(t, _list, find.byKey(const Key('home-more-categories')));
    expect(find.byKey(const Key('home-unsaved')), findsOneWidget);
    await t.tap(find.byKey(const Key('home-save')));
    await t.pumpAndSettle();
    final saved = api.savedLayouts.single;
    expect(saved.city, isNull);
    expect(saved.blocks.map((b) => b.key), ['categories', 'banners', ...homeSectionKeys.skip(2)]);
    expect(saved.blocks[0].limit, 7);
    expect(saved.blocks[1].enabled, isFalse);
    expect(find.text('Сохранено'), findsOneWidget);
    expect(find.byKey(const Key('home-unsaved')), findsNothing);
  });

  testWidgets('dragging the handle reorders blocks', (t) async {
    final api = FakeHomeApi();
    await pumpHome(t, homeScreen(api), size: const Size(800, 1400));
    final handle = find.descendant(of: find.byKey(const Key('home-block-banners')), matching: find.byIcon(Icons.drag_indicator));
    final gesture = await t.startGesture(t.getCenter(handle));
    await t.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, 20));
      await t.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('home-save')));
    await t.pumpAndSettle();
    expect(api.savedLayouts.single.blocks.first.key, 'categories');
  });

  testWidgets('city gets its own layout and can go back to the common one', (t) async {
    final api = FakeHomeApi();
    await pumpHome(t, homeScreen(api));
    await t.tap(find.byKey(const Key('home-city')));
    await t.pumpAndSettle();
    await t.tap(find.text('Алматы').last);
    await t.pumpAndSettle();
    expect(find.textContaining('использует общий макет'), findsOneWidget);
    expect(find.byKey(const Key('home-reset')), findsNothing);
    await t.tap(find.byKey(const Key('home-save')));
    await t.pumpAndSettle();
    expect(api.savedLayouts.single.city, 'almaty');
    expect(find.text('У города свой макет.'), findsOneWidget);
    await t.tap(find.byKey(const Key('home-reset')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('home-reset-confirm')));
    await t.pumpAndSettle();
    expect(api.resets, ['almaty']);
    expect(find.textContaining('использует общий макет'), findsOneWidget);
  });

  testWidgets('switching the city with a draft asks first', (t) async {
    final api = FakeHomeApi();
    await pumpHome(t, homeScreen(api));
    await tapIn(t, _list, find.byKey(const Key('home-more-banners')));
    await t.drag(find.byKey(const Key(_list)), const Offset(0, 2000));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('home-city')));
    await t.pumpAndSettle();
    await t.tap(find.text('Астана').last);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
    await t.tap(find.byKey(const Key('unsaved-stay')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home-unsaved')), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
  });

  testWidgets('a stored period that ends before it starts blocks saving until cleared', (t) async {
    final api = FakeHomeApi();
    api.layouts[''] = layoutOf(null, blocks: [
      HomeBlock(key: 'banners', enabled: true, limit: 3, startsAt: DateTime.utc(2026, 2), endsAt: DateTime.utc(2026)),
      for (final k in homeSectionKeys.skip(1)) HomeBlock(key: k, enabled: true, limit: 6),
    ]);
    await pumpHome(t, homeScreen(api));
    expect(find.text('Окончание должно быть позже начала'), findsOneWidget);
    await tapIn(t, _list, find.byKey(const Key('home-more-banners')));
    expect(_action(t, 'home-save'), isNull);
    await tapIn(t, _list, find.byKey(const Key('home-window-banners-end-clear')));
    expect(_action(t, 'home-save'), isNotNull);
  });

  testWidgets('server refusal of a save is shown and the draft stays', (t) async {
    final api = FakeHomeApi()..writeError = const ControlApiException(403, 'forbidden', 'cid-7');
    await pumpHome(t, homeScreen(api));
    await tapIn(t, _list, find.byKey(const Key('home-more-banners')));
    await t.tap(find.byKey(const Key('home-save')));
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.byKey(const Key('home-save-error'))).data, contains('CATALOG_WRITE'));
    expect(t.widget<Text>(find.byKey(const Key('home-save-error'))).data, contains('cid-7'));
    expect(_action(t, 'home-save'), isNotNull);
  });

  testWidgets('forbidden and failed reads are stated honestly', (t) async {
    final api = FakeHomeApi()..readError = const ControlApiException(403, 'forbidden');
    await pumpHome(t, homeScreen(api));
    expect(find.byKey(const Key('forbidden')), findsOneWidget);
    for (final name in ['collections', 'offers']) {
      await _openTab(t, name);
    }
    expect(find.byKey(const Key('forbidden')), findsOneWidget);
    api.readError = StateError('offline');
    await t.tap(find.byKey(const Key('home-refresh')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home-error')), findsOneWidget);
  });

  testWidgets('without CATALOG_WRITE the section is read-only', (t) async {
    await pumpHome(t, AccessScope(access: _NoWrite(), child: homeScreen(FakeHomeApi())));
    expect(find.textContaining('Только просмотр'), findsOneWidget);
    expect(find.byKey(const Key('home-save')), findsNothing);
    expect(t.widget<Switch>(find.byKey(const Key('home-enabled-banners'))).onChanged, isNull);
    await _openTab(t, 'collections');
    expect(find.byKey(const Key('home-create')), findsNothing);
    expect(find.byKey(const Key('home-collection-c1')), findsOneWidget);
  });

  testWidgets('empty lists show an empty state with a create button', (t) async {
    final api = FakeHomeApi()
      ..collectionItems = []
      ..offerItems = [];
    await pumpHome(t, homeScreen(api));
    await _openTab(t, 'collections');
    expect(find.text('Подборок пока нет'), findsOneWidget);
    expect(find.byKey(const Key('home-create')), findsOneWidget);
    await _openTab(t, 'offers');
    expect(find.text('Спецпредложений пока нет'), findsOneWidget);
  });

  testWidgets('collection editing: reorder, remove, add and save', (t) async {
    final api = FakeHomeApi();
    await pumpHome(t, homeScreen(api));
    await _openTab(t, 'collections');
    await t.tap(find.byKey(const Key('home-collection-c1')));
    await t.pumpAndSettle();
    const form = 'home-collection-form';
    await tapIn(t, form, find.byKey(const Key('home-col-up-s2')));
    await tapIn(t, form, find.byKey(const Key('home-col-remove-s1')));
    await tapIn(t, form, find.byKey(const Key('home-col-add')));
    // Only services of the collection city that are not in it yet.
    expect(find.byKey(const Key('home-pick-s1')), findsOneWidget);
    expect(find.byKey(const Key('home-pick-s2')), findsNothing);
    expect(find.byKey(const Key('home-pick-s3')), findsNothing);
    await t.tap(find.byKey(const Key('home-pick-s1')));
    await t.pumpAndSettle();
    await _type(t, form, 'home-col-title-en', '');
    await reveal(t, form, find.byKey(const Key('home-col-save')));
    expect(_action(t, 'home-col-save'), isNull, reason: 'all three titles or none');
    await _type(t, form, 'home-col-title-en', 'Summer');
    await tapIn(t, form, find.byKey(const Key('home-col-save')));
    final saved = api.savedCollections.single;
    expect(saved.id, 'c1');
    expect(saved.services.map((s) => s.id), ['s2', 's1']);
    expect(saved.titleEn, 'Summer');
    expect(saved.startsAt, DateTime.utc(2026, 6, 1, 4));
    expect(find.byKey(const Key('home-collection-form')), findsNothing);
  });

  testWidgets('leaving an edited collection asks first; a city mismatch blocks saving', (t) async {
    final api = FakeHomeApi();
    await pumpHome(t, homeScreen(api));
    await _openTab(t, 'collections');
    await t.tap(find.byKey(const Key('home-collection-c1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('home-col-city')));
    await t.pumpAndSettle();
    await t.tap(find.text('Астана').last);
    await t.pumpAndSettle();
    await reveal(t, 'home-collection-form', find.byKey(const Key('home-col-save')));
    expect(_action(t, 'home-col-save'), isNull);
    expect(find.textContaining('другого города'), findsNWidgets(2));
    await t.tap(find.byKey(const Key('form-back')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
    await t.tap(find.byKey(const Key('unsaved-discard')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home-collection-form')), findsNothing);
    expect(api.savedCollections, isEmpty);
  });

  testWidgets('a new offer requires service, percent, period and partner agreement', (t) async {
    final api = FakeHomeApi();
    await pumpHome(t, homeScreen(api));
    await _openTab(t, 'offers');
    await t.tap(find.byKey(const Key('home-create')));
    await t.pumpAndSettle();
    const form = 'home-offer-form';
    expect(find.textContaining('клиент платит меньше и партнёр получает меньше'), findsOneWidget);
    await tapIn(t, form, find.byKey(const Key('home-offer-service')));
    await t.tap(find.byKey(const Key('home-pick-s1')));
    await t.pumpAndSettle();
    await _type(t, form, 'home-offer-percent', '95');
    await _type(t, form, 'home-offer-agreement', 'Договорились по телефону');
    for (final end in ['start', 'end']) {
      await tapIn(t, form, find.byKey(Key('home-offer-window-$end')));
      // Date, then time; the end is moved one month later.
      if (end == 'end') {
        await t.tap(find.byTooltip('Следующий месяц'));
        await t.pumpAndSettle();
        await t.tap(find.text('15'));
      }
      await t.tap(find.text('ОК'));
      await t.pumpAndSettle();
      await t.tap(find.text('ОК'));
      await t.pumpAndSettle();
    }
    await reveal(t, form, find.byKey(const Key('home-offer-save')));
    expect(_action(t, 'home-offer-save'), isNull, reason: '95 % is out of range');
    await _type(t, form, 'home-offer-percent', '15');
    await tapIn(t, form, find.byKey(const Key('home-offer-save')));
    final saved = api.savedOffers.single;
    expect(saved.id, isNull);
    expect([saved.offer.serviceId, saved.offer.percent, saved.offer.subtitleRu], ['s1', 15, null]);
    expect(saved.offer.endsAt.isAfter(saved.offer.startsAt), isTrue);
    expect(saved.offer.startsAt.isUtc, isTrue);
  });

  for (final (code, status, text) in [
    ('offer_overlap', 409, 'пересекающийся период'),
    ('discount_requires_fixed_price', 422, 'фиксированной ценой'),
    ('service_not_found', 422, 'Услуга не найдена'),
    ('offer_not_found', 404, 'Предложение не найдено'),
    ('validation_failed', 400, 'Проверьте поля'),
  ]) {
    testWidgets('offer error $code is explained in the form', (t) async {
      final api = FakeHomeApi()..writeError = ControlApiException(status, code);
      await pumpHome(t, homeScreen(api));
      await _openTab(t, 'offers');
      await t.tap(find.byKey(const Key('home-offer-o1')));
      await t.pumpAndSettle();
      await tapIn(t, 'home-offer-form', find.byKey(const Key('home-offer-save')));
      await reveal(t, 'home-offer-form', find.byKey(const Key('home-form-error')));
      expect(t.widget<Text>(find.byKey(const Key('home-form-error'))).data, contains(text));
    });
  }

  testWidgets('banners tab reuses the banner list and the form has the publication window', (t) async {
    final banners = FakeBanners()
      ..items = [
        ControlBanner(
          id: 'b1', titleRu: 'Зима', titleKk: 'Қыс', titleEn: 'Winter', ctaRu: 'ОК', ctaKk: 'ОК', ctaEn: 'OK',
          actionType: 'catalog', startsAt: DateTime.utc(2026, 12, 1, 4), campaignId: 'camp-1',
        ),
      ];
    await pumpHome(t, homeScreen(FakeHomeApi(), banners: banners));
    await _openTab(t, 'banners');
    expect(find.byKey(const Key('mkt-tab-0')), findsNothing);
    await tapIn(t, 'mkt-scroll', find.byKey(const Key('banner-b1')));
    await t.ensureVisible(find.byKey(const Key('mkt-save')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('mkt-window-start-clear')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('mkt-save')));
    await t.tap(find.byKey(const Key('mkt-save')));
    await t.pumpAndSettle();
    expect(banners.saved.single.startsAt, isNull);
    expect(banners.saved.single.campaignId, 'camp-1');
  });

  for (final lang in ['kk', 'en']) {
    testWidgets('strings are localized in $lang', (t) async {
      await pumpHome(t, homeScreen(FakeHomeApi()), lang: lang);
      final kk = lang == 'kk';
      expect(find.text(kk ? 'Блоктар' : 'Blocks'), findsOneWidget);
      expect(find.textContaining(kk ? 'Жарнамалық баннерлер' : 'Promo banners'), findsOneWidget);
      expect(find.text(kk ? 'Ортақ макет' : 'Common layout'), findsOneWidget);
      await _openTab(t, 'offers');
      expect(find.textContaining(kk ? 'нақты жеңілдік' : 'real discount'), findsOneWidget);
    });
  }

  for (final (size, brightness) in [
    (const Size(360, 740), Brightness.light),
    (const Size(360, 740), Brightness.dark),
    (const Size(1440, 900), Brightness.light),
    (const Size(1440, 900), Brightness.dark),
  ]) {
    testWidgets('no overflow at ${size.width.toInt()} ${brightness.name}', (t) async {
      for (final lang in ['ru', 'kk']) {
        await pumpHome(t, KeyedSubtree(key: ValueKey(lang), child: homeScreen(FakeHomeApi())), size: size, lang: lang, brightness: brightness);
        expect(Theme.of(t.element(find.byKey(const Key('home-tab-blocks')))).brightness, brightness);
        await tapIn(t, _list, find.byKey(const Key('home-period-popular')));
        await tapIn(t, _list, find.byKey(const Key('home-period-new')));
        await _openTab(t, 'banners');
        for (final (name, card, form, save) in [
          ('collections', 'home-collection-c1', 'home-collection-form', 'home-col-save'),
          ('offers', 'home-offer-o1', 'home-offer-form', 'home-offer-save'),
        ]) {
          await _openTab(t, name);
          await t.tap(find.byKey(Key(card)));
          await t.pumpAndSettle();
          await reveal(t, form, find.byKey(Key(save)));
          await t.tap(find.byKey(const Key('form-back')));
          await t.pumpAndSettle();
        }
        expect(t.takeException(), isNull);
      }
    });
  }

  for (final size in [const Size(400, 800), const Size(1200, 800)]) {
    testWidgets('shell opens the section after catalog and guards a draft at ${size.width.toInt()}', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        theme: zangarLightTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ControlShell(
          api: FakeApi([]), partners: FakePartners(), support: FakeSupport(), catalog: HomeCatalog(),
          home: FakeHomeApi(), settings: AppSettings(), onSignOut: () {},
        ),
      ));
      await t.pumpAndSettle();
      final wide = size.width >= 960;
      Future<void> go(String key) async {
        if (!wide) return tab(t, key);
        final item = find.byKey(Key(key));
        if (item.evaluate().isEmpty) {
          await t.scrollUntilVisible(item, 120, scrollable: find.descendant(of: find.byKey(const Key('control-sidebar')), matching: find.byType(Scrollable)).first);
        }
        await t.ensureVisible(item);
        await t.tap(item);
        await t.pumpAndSettle();
      }

      await go('tab-home-screen');
      expect(find.byKey(const Key('section-home-screen')), findsOneWidget);
      await tapIn(t, _list, find.byKey(const Key('home-more-banners')));
      await go('tab-settings');
      expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
      await t.tap(find.byKey(const Key('unsaved-stay')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('home-unsaved')), findsOneWidget);
      await go('tab-settings');
      await t.tap(find.byKey(const Key('unsaved-discard')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('profile')), findsOneWidget);
    });
  }
}

class _NoWrite extends ControlAccess {
  _NoWrite() : super();

  @override
  bool can(String permission) => false;

  @override
  OperatorMe? get me => (subject: 'x', role: 'viewer', bootstrap: false, permissions: <String>{});
}
