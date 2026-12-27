import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:zangar_identity/zangar_identity.dart';

import 'home_models.dart';

typedef CategorySnapshot = ({DateTime saved, String city, List<String> titles});

/// One guest snapshot. Never serialize HomeData, which can contain personal cards.
class OfflineCategories {
  OfflineCategories(this.store, {this.clock = DateTime.now});

  final SecureStore? store;
  final DateTime Function() clock;
  static const _storageSlot = 'zangar.guest.categories.v1';

  Future<void> save(HomeData data, String lang, String? city) async {
    if (city == null || city != data.city.slug) return;
    try {
      final section = data.sections.where((s) => s.key == 'categories').firstOrNull;
      final titles = data.categories.take((section?.limit ?? 0).clamp(0, 20).toInt())
          .map((c) => c.title).where((t) => t.isNotEmpty && t.length <= 120).toList();
      if (titles.isEmpty) {
        await store?.delete(_storageSlot);
        return;
      }
      await store?.write(_storageSlot, jsonEncode({
        'slug': city, 'name': data.city.name, 'lang': lang,
        'at': clock().millisecondsSinceEpoch, 'titles': titles,
      }));
    } on Object {
      // A locked or full keystore must never break online browsing.
    }
  }

  Future<CategorySnapshot?> fallback(Object error, String lang, String? city) async {
    if (city == null || (error is! TimeoutException && error is! http.ClientException)) return null;
    try {
      final raw = await store?.read(_storageSlot);
      if (raw == null) return null;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (data['slug'] != city || data['lang'] != lang) return null;
      final saved = DateTime.fromMillisecondsSinceEpoch(data['at'] as int);
      final age = clock().difference(saved);
      if (age.isNegative || age >= const Duration(days: 1)) return null;
      final titles = List<String>.from(data['titles'] as List);
      return (saved: saved, city: data['name'] as String, titles: titles);
    } on Object {
      return null;
    }
  }
}
