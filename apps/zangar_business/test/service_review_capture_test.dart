import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/services/services_api.dart';
import 'package:zangar_business/ui/service_categories_screen.dart';
import 'package:zangar_business/ui/service_details_screen.dart';
import 'package:zangar_business/ui/service_status_screen.dart';
import 'package:zangar_business/ui/service_wizard.dart';
import 'package:zangar_business/ui/services_screen.dart';

import 'service_fixtures.dart';
import 'support/shot.dart';

/// Opt-in captures of the 2026-12-24 services review, refs 33-46 (no-ops without the env vars).
final _png = base64Decode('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');

class _Services extends FakeServices {
  _Services(super.items, {this.names = const ['Сантехника', 'Электрика', 'Кондиционеры и вентиляция', 'Отделочные работы', 'Ремонт и сборка', 'Бытовая техника', 'Мебель и интерьер', 'Сад и участок', 'Другое']});
  final List<String> names;
  @override
  Future<List<ServiceCategory>> categories() async => [
    for (final (i, n) in names.indexed) ServiceCategory(id: 'c$i', titleRu: n, titleKk: n, titleEn: n),
  ];
}

OfferService _offer(String id, String title, int price, {String summary = '', String category = 'c0', bool active = true, String moderation = 'approved', int slot = 60}) => OfferService(
  id: id,
  title: title,
  summary: summary,
  priceFrom: price,
  masterName: 'Ерлан',
  included: const ['Выезд'],
  workStart: '09:00',
  workEnd: '18:00',
  slotMinutes: slot,
  active: active,
  categoryId: category,
  moderationState: moderation,
);

final _tap = _offer('s1', 'Замена смесителя', 8000, summary: 'Демонтаж старого смесителя, установка нового, подключение и проверка на протечки.');

_Services _list() => _Services([
  _offer('s1', 'Сантехника', 5000, summary: 'Ремонт, установка, замена'),
  _offer('s2', 'Электрика', 5000, summary: 'Монтаж, ремонт, замена'),
  _offer('s3', 'Ремонт кондиционеров', 8000, summary: 'Обслуживание и заправка', moderation: 'pending'),
  _offer('s4', 'Мелкий ремонт', 3000, summary: 'Бытовые работы по дому'),
  _offer('s5', 'Отделочные работы', 10000, summary: 'Покраска, плитка, обои', active: false),
]);

_Services _one() => _Services([_tap])
  ..galleryData = const [
    GalleryImage(id: 'g1', order: 0, available: true),
    GalleryImage(id: 'g2', order: 1, available: true),
    GalleryImage(id: 'g3', order: 2, available: true),
  ]
  ..analyticsData = const ServiceAnalytics(serviceId: 's1', days: 30, views: 246, orders: 12, completed: 9, cancelled: 1, declined: 2, revenueTenge: 96000, daily: []);

Future<void> _tapKey(WidgetTester t, String key) async {
  if (find.byKey(Key(key)).evaluate().isEmpty) {
    await t.scrollUntilVisible(find.byKey(Key(key)), 200, scrollable: find.byType(Scrollable).first);
  }
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  void shot(String ref, Widget Function() screen, {Future<void> Function(WidgetTester)? then}) {
    testWidgets('capture review ref$ref', skip: !shotsEnabled, (t) async {
      await captureScreen(t, 'ref$ref', screen(), settle: (t) async {
        await t.pumpAndSettle();
        await then?.call(t);
        await t.runAsync(() async {
          for (final e in find.byType(Image).evaluate()) {
            final image = (e.widget as Image).image;
            if (image is MemoryImage) await precacheImage(image, e);
          }
        });
        await t.pumpAndSettle();
      });
    });
  }

  shot('33', () => ServicesScreen(api: _list()));
  shot('34', () => ServiceWizardScreen(api: _one(), initialCategory: 'c0'));
  for (var step = 1; step <= 4; step++) {
    shot('${34 + step}', () => ServiceWizardScreen(api: _one(), initialCategory: 'c0', photoPicker: FakePhotoPicker(Uint8List.fromList(_png))), then: (t) async {
      await _tapKey(t, 'wiz-next');
      await t.enterText(find.byKey(const Key('svc-title')), 'Замена смесителя');
      await t.enterText(find.byKey(const Key('svc-summary')), 'Демонтаж старого смесителя, установка нового, подключение и проверка на протечки.');
      await t.enterText(find.byKey(const Key('svc-master')), 'Ерлан');
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      if (step == 1) return;
      // Add-ons are part of the details step (BZ-V3-093).
      await _tapKey(t, 'svc-addon-add');
      await t.enterText(find.byKey(const Key('svc-addon-title')), 'Срочный вызов');
      await t.enterText(find.byKey(const Key('svc-addon-price')), '2000');
      await _tapKey(t, 'svc-addon-confirm');
      await _tapKey(t, 'wiz-next');
      await t.enterText(find.byKey(const Key('svc-price')), '8000');
      await _tapKey(t, 'svc-visit-check');
      await t.enterText(find.byKey(const Key('svc-visit-fee')), '1000');
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      if (step == 2) return;
      await _tapKey(t, 'wiz-next');
      for (var i = 0; i < 3; i++) {
        await _tapKey(t, 'wiz-photo-add');
      }
      await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await t.pumpAndSettle();
      if (step == 3) return;
      await _tapKey(t, 'wiz-next');
    });
  }
  shot('39', () => ServicePublishedScreen(api: _one(), offer: _tap));
  shot('40', () => ServiceDetailsScreen(api: _one(), offer: _tap));
  shot('42', () => ServiceFormScreen(api: _one(), existing: _tap));
  shot('43', () => ServiceStatusScreen(api: _one(), offer: _tap, categoryName: 'Сантехника'));
  shot('44', () => ServiceStatusScreen(api: _one(), offer: _tap, categoryName: 'Сантехника'), then: (t) => _tapKey(t, 'svc-status-toggle'));
  _Services cats() => _Services([
    for (var i = 0; i < 4; i++) _offer('a$i', ['Замена смесителя', 'Установка сифона', 'Установка унитаза', 'Подключение стиральной машины'][i], [8000, 5000, 25000, 7000][i], category: 'c0', active: i != 2, slot: [60, 30, 120, 60][i]),
    for (var i = 0; i < 3; i++) _offer('b$i', 'Услуга', 5000, category: 'c1'),
    for (var i = 0; i < 2; i++) _offer('c$i', 'Услуга', 5000, category: 'c2'),
    for (var i = 0; i < 2; i++) _offer('d$i', 'Услуга', 5000, category: 'c3'),
    _offer('e0', 'Услуга', 5000, category: 'c4'),
  ], names: const ['Сантехника', 'Электрика', 'Ремонт', 'Уборка', 'Сборка мебели']);
  shot('45', () => ServiceCategoriesScreen(api: cats()));
  shot('46', () => ServiceCategoriesScreen(api: cats()), then: (t) => _tapKey(t, 'category-c0'));
}
