import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/catalog/catalog_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_control/ui/service_editor/service_editor_screen.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'service_editor_wired_test.dart' show FakeEditor;
import 'support/admin_fakes.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi;

/// V3.1 captures of the catalog and geography screens (Figma 127:246659, 246747, 246827, 250774, 250814), with
/// synthetic data.
const _desk = Size(1440, 900);
const _phone = Size(390, 844);

class _Catalog extends FakeCatalog {
  _Catalog() {
    cats = [
      for (final (i, (ru, kk, en)) in [
        ('Сантехника', 'Сантехника', 'Plumbing'),
        ('Электрика', 'Электрика', 'Electrics'),
        ('Уборка', 'Тазалау', 'Cleaning'),
        ('Кондиционеры', 'Кондиционерлер', 'Air conditioning'),
        ('Мебель', 'Жиһаз', 'Furniture'),
      ].indexed)
        Category(id: 'c${i + 1}', titleRu: ru, titleKk: kk, titleEn: en, sortOrder: i + 1, active: i != 4),
    ];
    items = [
      for (final (i, (title, cat, partner, city, price, featured)) in [
        ('Замена смесителя', 'c1', 'СанТехПро', 'almaty', 8000, true),
        ('Устранение засора', 'c1', 'СанТехПро', 'almaty', 6000, false),
        ('Замена розетки', 'c2', 'ЭлектроДом', 'astana', 4000, false),
        ('Генеральная уборка', 'c3', 'Чисто Дом', 'almaty', 24000, true),
        ('Чистка кондиционера', 'c4', 'КлиматСервис', 'shymkent', 12000, false),
        ('Сборка шкафа', 'c5', 'МебельСервис', 'almaty', 12000, false),
        ('Мытьё окон', 'c3', 'Чисто Дом', 'almaty', 9000, false),
      ].indexed)
        CatalogService(id: 's${i + 1}', title: title, categoryId: cat, partnerName: partner, city: city, priceFrom: price, active: i != 6, featured: featured),
    ];
  }

  @override
  Future<List<CityAdminRow>> adminCities() async => const [
    CityAdminRow(slug: 'almaty', nameRu: 'Алматы', nameKk: 'Алматы', nameEn: 'Almaty', centerLat: 43.238, centerLon: 76.889, south: 43.12, west: 76.72, north: 43.42, east: 77.17),
    CityAdminRow(slug: 'astana', nameRu: 'Астана', nameKk: 'Астана', nameEn: 'Astana', centerLat: 51.128, centerLon: 71.43),
    CityAdminRow(slug: 'shymkent', nameRu: 'Шымкент', nameKk: 'Шымкент', nameEn: 'Shymkent', centerLat: 42.341, centerLon: 69.59),
    CityAdminRow(slug: 'karaganda', nameRu: 'Караганда', nameKk: 'Қарағанды', nameEn: 'Karaganda', active: false, centerLat: 49.807, centerLon: 73.085),
  ];

  @override
  Future<List<CityRow>> cities(String lang) async => const [
    CityRow(slug: 'almaty', name: 'Алматы'),
    CityRow(slug: 'astana', name: 'Астана'),
    CityRow(slug: 'shymkent', name: 'Шымкент'),
  ];
}

Widget _app() {
  final access = makeAccess();
  final settings = AppSettings();
  access.load();
  return AccessScope(
    access: access,
    child: ListenableBuilder(
      listenable: access,
      builder: (context, _) => ControlShell(
        api: FakeApi([]),
        partners: FakePartners(),
        support: FakeSupport(),
        catalog: _Catalog(),
        access: access,
        settings: settings,
        onSignOut: () {},
      ),
    ),
  );
}

Widget _editor() => Scaffold(
  body: SafeArea(child: ServiceEditorScreen(api: FakeEditor(), catalog: _Catalog(), serviceId: 's1')),
);

/// Taps the key when the screen has it (some steps exist only after the port).
Future<void> _tap(WidgetTester t, String key) async {
  if (find.byKey(Key(key)).evaluate().isEmpty && key.startsWith('tab-')) {
    if (find.byKey(const Key('tab-more')).evaluate().isNotEmpty) {
      await t.tap(find.byKey(const Key('tab-more')));
      await t.pumpAndSettle();
    }
  }
  final f = find.byKey(Key(key));
  if (f.evaluate().isEmpty) return;
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  await t.tap(f.first);
  await t.pumpAndSettle();
}

void main() {
  const screens = <String, List<String>>{
    'services': ['tab-catalog'],
    'categories': ['tab-catalog', 'cat-seg-categories', 'category-c1'],
    'coverage': ['tab-catalog', 'cat-seg-cities'],
    'geography': ['tab-geography'],
    'service-form': [],
  };
  for (final e in screens.entries) {
    for (final (suffix, size, mode) in [('', _desk, ThemeMode.light), ('-phone', _phone, ThemeMode.light), ('-dark', _desk, ThemeMode.dark)]) {
      if (mode == ThemeMode.dark && e.key != 'services') continue;
      testWidgets('capture v31 ${e.key}$suffix', skip: !shotsEnabled, (t) async {
        await captureScreen(t, '${e.key}$suffix', e.key == 'service-form' ? _editor() : _app(), logical: size, mode: mode, settle: (t) async {
          await t.pumpAndSettle();
          for (final key in e.value) {
            await _tap(t, key);
          }
        });
      });
    }
  }
}
