import 'dart:async';

import 'package:flutter/foundation.dart';

import 'verticals_api.dart';

/// The directions shown on Home and in Services. Only directions this build can open are offered. Until the server answers, and when
/// it cannot (an older backend, no network), the list is empty and the screens offer Home Services, which every build has.
class VerticalsController extends ChangeNotifier {
  VerticalsController(this._api, {this.openable = const {Vertical.homeServices}, this.changes, this.isAvailable}) {
    changes?.addListener(notifyListeners);
  }

  /// Fires when a direction's own server switches it on or off.
  final Listenable? changes;
  final bool Function(String code)? isAvailable;

  final VerticalsApi? _api;

  /// Codes of the directions this build has screens for.
  final Set<String> openable;

  List<Vertical>? _items;
  String? _key;
  int _seq = 0;
  bool _disposed = false;

  /// Null: the server has not told (yet).
  List<Vertical>? get items {
    final all = _items;
    final check = isAvailable;
    return all == null || check == null ? all : [for (final v in all) if (check(v.code)) v];
  }

  /// Loads for a city and language; repeated calls with the same pair do nothing unless [force].
  Future<void> load({String? city, required String lang, bool force = false}) async {
    final api = _api;
    final key = '$city|$lang';
    if (api == null || (!force && key == _key)) return;
    _key = key;
    final seq = ++_seq;
    try {
      final all = await api.verticals(city: city, lang: lang);
      if (_disposed || seq != _seq) return;
      _items = [for (final v in all) if (openable.contains(v.code)) v];
      notifyListeners();
    } on Object {
      // Keep the last answer; a later call retries.
      if (!_disposed && seq == _seq) _key = null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    changes?.removeListener(notifyListeners);
    super.dispose();
  }
}
