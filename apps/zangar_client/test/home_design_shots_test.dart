import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/home/home_cards.dart';
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/search/search_models.dart' show CatalogMaster;
import 'package:zangar_client/shell/scope.dart';

import 'booking_test.dart' show FakeBackend, pause, signedIn;
import 'support/shot.dart';

/// Opt-in captures of the whole Home for comparison with the owner reference (see support/shot.dart). Not part of the normal run.
/// `ZANGAR_PHOTOS` is a folder of stand-in pictures named like the URLs below: the data is TEST data, only the layout is compared.
void main() {
  final photos = Platform.environment['ZANGAR_PHOTOS'];
  for (final (name, dark) in [('home-light', false), ('home-dark', true)]) {
    testWidgets(name, skip: !shotsEnabled || photos == null, (t) async {
      await loadShotFonts();
      debugHomePhotos = (url) => FileImage(File('$photos/$url.png'));
      addTearDown(() => debugHomePhotos = null);
      // Decode outside the fake clock first: the app then finds every picture already in the image cache.
      await t.runAsync(() async {
        for (final f in Directory(photos!).listSync().whereType<File>()) {
          final done = Completer<void>();
          FileImage(File(f.path)).resolve(ImageConfiguration.empty).addListener(ImageStreamListener((_, _) => done.isCompleted ? null : done.complete()));
          await done.future;
        }
      });
      final key = GlobalKey();
      final b = FakeBackend()..homeData = _data;
      await signedIn(t, b, openServices: false, size: const Size(393, 2160), wrap: (c) => RepaintBoundary(key: key, child: c));
      if (dark) ShellScope.of(t.element(find.byKey(const Key('super-home')))).settings.setTheme(ThemeMode.dark);
      await pause(t);
      await shotOf(t, key, name, pixelRatio: 950 / 393);
    });
  }
}

HomeCard _card(String id, String title, int price, {bool fixed = false}) =>
    HomeCard(id: id, title: title, priceFromTenge: price, favorite: false, imageUrl: id, priceType: fixed ? 'fixed' : 'from');

HomeMaster _master(String id, String name, String trade, double rating, int reviews) =>
    HomeMaster(master: CatalogMaster(id: id, name: name, specialty: trade, photoUrl: id, verified: true, rating: rating, reviewCount: reviews));

final _data = HomeData(
  city: const HomeCity(slug: 'almaty', name: 'Алматы'),
  unread: 0,
  banners: const [HomeBanner(id: 'b', title: 'Домашние услуги для вашего дома', subtitle: '', cta: 'Заказать услугу', action: BannerAction(type: 'catalog'))],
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
  popular: [_card('light', 'Монтаж освещения', 5000), _card('faucet', 'Установка смесителя', 6000), _card('toilet', 'Установка унитаза', 15000), _card('socket', 'Установка розеток', 3000)],
  masters: [_master('m1', 'Ерлан Садыков', 'Сантехник', 4.9, 127), _master('m2', 'Руслан Иманов', 'Электрик', 4.8, 96)],
  seasonal: [_card('ac', 'Обслуживание кондиционера', 8000), _card('window', 'Утепление окон', 6000)],
  offers: const [HomeOffer(id: 'o', serviceId: 's', serviceTitle: 'Установка кондиционера', percent: 10, subtitle: 'на установку кондиционера', priceFromTenge: 18000, originalPriceTenge: 20000, imageUrl: 'offer')],
  recommended: [_card('wall', 'Поклейка обоев', 4500), _card('furn', 'Сборка мебели', 5000)],
  recent: [_card('shower', 'Установка душевой системы', 12000), _card('hood', 'Установка вытяжки', 9000)],
  repeats: [HomeRepeat(orderId: 'r', serviceId: 'faucet', title: 'Установка смесителя', orderedAt: DateTime(2025, 1, 12), categoryIcon: 'plumbing')],
  newServices: [_card('tv', 'Монтаж телевизора', 7000), _card('washer', 'Подключение стиральной машины', 5500)],
);
