import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/home/offline_categories.dart';
import 'package:zangar_identity/zangar_identity.dart';

void main() {
  const data = HomeData(
    city: HomeCity(slug: 'city', name: 'City'),
    unread: 56,
    categories: [HomeCategory(id: 'id', title: 'Repair', icon: 'private-url')],
  );
  final error = TimeoutException('offline');

  test('guest categories survive restart only for the selected city and locale', () async {
    final store = InMemoryStore();
    await OfflineCategories(store).save(data, 'en', 'city');
    final reopened = OfflineCategories(store);
    expect((await reopened.fallback(error, 'en', 'city'))?.titles, ['Repair']);
    expect(await reopened.fallback(error, 'kk', 'city'), isNull);
    expect(await reopened.fallback(error, 'en', 'other'), isNull);
    expect(await reopened.fallback(error, 'en', null), isNull);
    expect(await reopened.fallback(Exception('403'), 'en', 'city'), isNull);
    final raw = await store.read('zangar.guest.categories.v1');
    expect(raw, isNot(contains('private-url')));
    expect(raw, isNot(contains('unread')));
  });

  test('expired, future, malformed and removed categories are unavailable', () async {
    final store = InMemoryStore();
    final start = DateTime(2026);
    var now = start;
    final cache = OfflineCategories(store, clock: () => now);
    await cache.save(data, 'ru', 'city');
    for (final hours in [-1, 24]) {
      now = start.add(Duration(hours: hours));
      expect(await cache.fallback(error, 'ru', 'city'), isNull);
    }
    now = start;
    await cache.save(HomeData(city: data.city, unread: 0), 'ru', 'city');
    expect(await cache.fallback(error, 'ru', 'city'), isNull);
    await store.write('zangar.guest.categories.v1', '{');
    expect(await cache.fallback(error, 'ru', 'city'), isNull);
  });
}
