import 'dart:async';

import 'package:flutter/foundation.dart';

import '../booking/http_backend.dart';
import '../home/home_controller.dart';
import 'details_api.dart';
import 'details_models.dart';

/// State of one service details screen. Data comes only from the server. The favourite heart shares the Home controller's optimistic,
/// serialized and rollback-safe toggle, so Home and this screen always agree; late answers of a previous session are ignored.
class ServiceDetailsController extends ChangeNotifier {
  ServiceDetailsController({required this._api, required this._home, required this.serviceId, this.city}) {
    _epoch = _home.epoch;
    _home.addListener(_onHome);
  }

  final ServiceDetailsApi _api;
  final HomeController _home;
  final String serviceId;
  final String? city;
  int _epoch = 0;

  ServiceDetails? _data;
  bool _loading = false;
  Object? _error;
  bool _notFound = false;
  bool _favorite = false;
  bool _disposed = false;
  int _generation = 0;
  String? _lang;

  ServiceDetails? get data => _data;
  bool get loading => _loading;

  /// The last load failed. Data from an earlier successful load stays visible next to the error.
  Object? get error => _error;
  bool get notFound => _notFound;
  bool get favorite => _favorite;

  /// The account that opened this screen signed out: the screen must close.
  bool get expired => _home.epoch != _epoch;

  Future<void> load(String lang) async {
    final mine = ++_generation;
    _lang = lang;
    _loading = true;
    _error = null;
    _notify();
    try {
      final d = await _api.details(serviceId, city: city, lang: lang);
      if (mine != _generation || expired) return;
      if (_data == null) unawaited(_home.viewed(serviceId)); // once per screen, not on every reload
      _data = d;
      _notFound = false;
      _favorite = _home.favoriteOverride(serviceId) ?? d.favorite;
    } on BookingApiException catch (e) {
      if (mine != _generation || expired) return;
      if (e.status == 404) {
        _notFound = true;
        _data = null;
      } else {
        _error = e;
      }
    } on Object catch (e) {
      if (mine != _generation || expired) return;
      _error = e;
    } finally {
      if (mine == _generation) {
        _loading = false;
        _notify();
      }
    }
  }

  Future<void> refresh() => load(_lang ?? 'ru');

  /// Optimistic toggle through the shared Home controller (coalesces fast taps, rolls back on failure).
  Future<void> toggleFavorite() {
    if (_data == null || expired) return Future.value();
    final now = _favorite;
    _favorite = !now;
    _notify();
    return _home.toggleFavorite(serviceId, current: now);
  }

  void _onHome() {
    final v = _home.favoriteOverride(serviceId);
    if (v != null && v != _favorite && !expired) _favorite = v;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _home.removeListener(_onHome);
    super.dispose();
  }
}
