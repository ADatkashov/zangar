import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';
import 'home_models.dart';
import 'home_offers.dart';

/// Operator side of the Client Home: block layout, curated collections and special offers. Banners keep their own
/// client (`marketing/banners_api.dart`). Reads need the Control role, writes the `CATALOG_WRITE` permission.
abstract class HomeManagementApi {
  Future<HomeLayout> layout({String? city});

  /// [blocks] in display order, every key exactly once.
  Future<HomeLayout> saveLayout(List<HomeBlock> blocks, {String? city});

  /// Drops the city's own layout.
  Future<void> resetLayout(String city);
  Future<List<HomeCollection>> collections();

  /// Creates when [HomeCollection.id] is empty, otherwise replaces.
  Future<HomeCollection> saveCollection(HomeCollection collection);
  Future<List<HomeOffer>> offers();

  /// Creates when [id] is null, otherwise replaces.
  Future<HomeOffer> saveOffer(HomeOfferInput offer, {String? id});
}

class HttpHomeManagementApi implements HomeManagementApi {
  HttpHomeManagementApi({required this.baseUrl, required this.send, this.timeout = ControlTimeouts.coldStart});
  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  static const _root = '/api/v1/control/home';

  Future<Object?> _call(String method, String path, {String? city, Object? body}) => controlJson(send, timeout, () {
    var uri = Uri.parse('$baseUrl$_root$path');
    if (city != null) uri = uri.replace(queryParameters: {'city': city});
    final r = http.Request(method, uri)..headers['Accept'] = 'application/json';
    if (body != null) {
      r.headers['Content-Type'] = 'application/json';
      r.body = jsonEncode(body);
    }
    return r;
  });

  static List<Map<String, dynamic>> _list(Object? body) => (body! as List).cast<Map<String, dynamic>>();

  @override
  Future<HomeLayout> layout({String? city}) async =>
      HomeLayout.fromJson(await _call('GET', '/sections', city: city) as Map<String, dynamic>);

  @override
  Future<HomeLayout> saveLayout(List<HomeBlock> blocks, {String? city}) async => HomeLayout.fromJson(
    await _call('PUT', '/sections', city: city, body: {'sections': [for (final b in blocks) b.toJson()]})
        as Map<String, dynamic>,
  );

  @override
  Future<void> resetLayout(String city) async {
    await _call('DELETE', '/sections', city: city);
  }

  @override
  Future<List<HomeCollection>> collections() async => [
    for (final j in _list(await _call('GET', '/collections'))) HomeCollection.fromJson(j),
  ];

  @override
  Future<HomeCollection> saveCollection(HomeCollection collection) async {
    final isNew = collection.id.isEmpty;
    final body = await _call(
      isNew ? 'POST' : 'PUT',
      isNew ? '/collections' : '/collections/${collection.id}',
      body: collection.toJson(),
    );
    return HomeCollection.fromJson(body as Map<String, dynamic>);
  }

  @override
  Future<List<HomeOffer>> offers() async => [
    for (final j in _list(await _call('GET', '/offers'))) HomeOffer.fromJson(j),
  ];

  @override
  Future<HomeOffer> saveOffer(HomeOfferInput offer, {String? id}) async {
    final body = await _call(
      id == null ? 'POST' : 'PUT',
      id == null ? '/offers' : '/offers/$id',
      body: offer.toJson(),
    );
    return HomeOffer.fromJson(body as Map<String, dynamic>);
  }
}
