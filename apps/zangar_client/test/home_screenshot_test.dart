import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/shell/scope.dart';

import 'booking_test.dart' show FakeBackend, pause, signedIn;

/// Home screenshot generator for the design comparison. NOT part of the normal run:
///   ZANGAR_SCREENSHOTS=OUT_DIR ZANGAR_FONTS=FLUTTER_SDK/bin/cache/artifacts/material_fonts flutter test test/home_screenshot_test.dart
/// It renders the Home at 393 x 786 dp with pixel ratio 887/393, i.e. exactly the size of the reference image (887 x 1774).
/// The data is TEST data and the photos are not loaded (no network in tests): these PNGs are for layout comparison only. They are NOT
/// screenshots of the running app; real screenshots come from the emulator run in CI.
void main() {
  final out = Platform.environment['ZANGAR_SCREENSHOTS'];
  final fonts = Platform.environment['ZANGAR_FONTS'];
  final skip = out == null || fonts == null;

  for (final dark in [false, true]) {
    testWidgets('home ${dark ? 'dark' : 'light'}', skip: skip, (t) async {
      ByteData load(String f) => ByteData.sublistView(Uint8List.fromList(File('$fonts/$f').readAsBytesSync()));
      // Home uses the Manrope/Inter fonts bundled in zangar_design (resolved by the test asset bundle). Roboto stands in for the platform
      // default font that every other screen uses.
      final roboto = FontLoader('Roboto')..addFont(Future.value(load('Roboto-Regular.ttf')))..addFont(Future.value(load('Roboto-Medium.ttf')))..addFont(Future.value(load('Roboto-Bold.ttf')));
      await roboto.load();
      for (final f in ['Manrope', 'Inter']) {
        final l = FontLoader('packages/zangar_design/$f')..addFont(Future.value(ByteData.sublistView(Uint8List.fromList(File('../../packages/zangar_design/fonts/$f-Variable.ttf').readAsBytesSync()))));
        await l.load();
      }
      final icons = FontLoader('MaterialIcons')..addFont(Future.value(load('MaterialIcons-Regular.otf')));
      await icons.load();
      final key = GlobalKey();
      final b = FakeBackend()
        ..unread = 1
        ..homeData = HomeData(
          city: const HomeCity(slug: 'almaty', name: 'Алматы'),
          unread: 1,
          banners: const [
            HomeBanner(id: 'b1', title: 'Домашние услуги для вашего дома', subtitle: 'Проверенные мастера, гарантия и безопасная оплата', cta: 'Заказать услугу', action: BannerAction(type: 'catalog')),
            HomeBanner(id: 'b2', title: 'Второй баннер', subtitle: 'Для проверки точек карусели', cta: 'Открыть', action: BannerAction(type: 'catalog')),
            HomeBanner(id: 'b3', title: 'Третий баннер', subtitle: 'Для проверки точек карусели', cta: 'Открыть', action: BannerAction(type: 'catalog')),
          ],
          categories: const [
            HomeCategory(id: 'c1', title: 'Сантехника', icon: 'plumbing'),
            HomeCategory(id: 'c2', title: 'Электрика', icon: 'electrical'),
            HomeCategory(id: 'c3', title: 'Ремонт', icon: 'repair'),
            HomeCategory(id: 'c4', title: 'Уборка', icon: 'cleaning'),
            HomeCategory(id: 'c5', title: 'Сборка мебели', icon: 'furniture'),
            HomeCategory(id: 'c6', title: 'Мелкий ремонт', icon: 'handyman'),
            HomeCategory(id: 'c7', title: 'Климат (кондиционеры)', icon: 'climate'),
            HomeCategory(id: 'c8', title: 'Другие услуги', icon: 'other'),
          ],
          popular: const [
            PopularService(id: 'p1', title: 'Установка смесителя', priceFromTenge: 6000, favorite: false),
            PopularService(id: 'p2', title: 'Монтаж освещения', priceFromTenge: 5000, favorite: false),
          ],
        );
      await signedIn(t, b, size: const Size(393, 786), openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c));
      t.view.physicalSize = const Size(887, 1774);
      t.view.devicePixelRatio = 887 / 393;
      t.view.padding = const FakeViewPadding(top: 90, bottom: 50); // status bar and gesture bar like the reference phone
      t.view.viewPadding = const FakeViewPadding(top: 90, bottom: 50);
      addTearDown(t.view.resetPadding);
      addTearDown(t.view.resetViewPadding);
      if (dark) ShellScope.of(t.element(find.byKey(const Key('super-home')))).settings.setTheme(ThemeMode.dark);
      await pause(t);
      await t.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as dynamic;
        final image = await boundary.toImage(pixelRatio: 887 / 393);
        final bytes = await image.toByteData(format: ImageByteFormat.png);
        File('$out/home-${dark ? 'dark' : 'light'}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
