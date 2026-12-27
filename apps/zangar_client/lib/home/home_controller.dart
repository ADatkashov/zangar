import 'dart:async';

import 'package:flutter/foundation.dart';

import '../booking/booking_transport.dart' show BookingApiException;
import '../booking/models.dart';
import '../shell/city_api.dart';
import 'home_api.dart';
import 'home_models.dart';
import 'offline_categories.dart';

/// State of the Home screen. All data comes from the server; only guest category labels are cached offline (favourites live in PostgreSQL, so they
/// survive a restart and follow the account). A favourite tap is shown at once and rolled back when the server refuses it.
class HomeController extends ChangeNotifier {
  HomeController(this._api, {this._offline, this._guestCities, this._guestRecent, this._isGuest = _never});

  static bool _never() => false;

  final OfflineCategories? _offline;
  CategorySnapshot? _snapshot;
  CategorySnapshot? get snapshot => _isGuest() ? _snapshot : null;
  final HomeApi _api;
  final GuestCityStore? _guestCities;
  final GuestRecentStore? _guestRecent;
  final bool Function() _isGuest;
  CityOption? _chosen; // picked in this session and not yet echoed by the server
  bool _cityOfPreviousSession = false;
  HomeData? _data;
  bool _loading = false;
  Object? _error;
  String? _lang;
  bool _favoriteFailed = false;
  int _generation = 0;
  int _epoch = 0; // bumped on sign-out: late favourite completions of a previous account are ignored
  final Map<String, bool> _confirmed = {}; // last value the server accepted
  final Map<String, bool> _desired = {}; // latest tap not yet confirmed
  final Map<String, bool> _latest = {}; // what the user sees after a tap (or after its rollback)
  final Set<String> _touched = {}; // services toggled since the current load started
  final Set<String> _inFlight = {};

  HomeData? get data => _data;
  bool get loading => _loading;

  /// The city every catalog request is made for. Null: not known yet, and the server applies the profile's city.
  String? get citySlug => _chosen?.slug ?? _guestCity ?? (_cityOfPreviousSession ? null : _data?.city.slug);
  String? get cityName => _data?.city.name ?? _chosen?.name;
  String? get _guestCity => _isGuest() ? _guestCities?.guestCity : null;

  /// The last load failed. Data from an earlier successful load stays visible (stale but real) next to the error.
  Object? get error => _error;
  bool get favoriteFailed => _favoriteFailed;
  void ackFavoriteFailure() => _favoriteFailed = false;

  /// Re-reads what is shown without a loading or stale state (realtime). Does nothing before the first answer.
  Future<void> refreshSilently() async {
    if (_data != null) await load(_lang ?? 'ru', silent: true);
  }

  /// Loads (or reloads) in [lang]. A newer call wins over an older one still in flight.
  Future<void> load(String lang, {bool silent = false}) async {
    final mine = ++_generation;
    _touched.removeWhere((id) => !_inFlight.contains(id)); // a write still on its way stays the newest truth
    _lang = lang;
    if (!silent) {
      _snapshot = null;
      _loading = true;
      _error = null;
      notifyListeners();
    }
    try {
      final d = await _fetch(lang);
      if (mine != _generation) return;
      unawaited(_offline?.save(d, lang, _guestCity));
      // A tap made after this read began is newer than the response: keep what the user chose.
      _confirmed.removeWhere((k, _) => !_inFlight.contains(k)); // the server's fresh answer is the new baseline
      _chosen = null; // the answer names the city from here on
      _cityOfPreviousSession = false;
      _data = d.withFavorites({for (final id in _touched) id: ?_latest[id]});
      _snapshot = null;
      _error = null;
    } on Object catch (e) {
      if (mine != _generation) return;
      if (_data == null && _guestCity != null && _offline != null) {
        final city = _guestCity;
        final cached = await _offline.fallback(e, lang, city);
        if (mine != _generation) return;
        if (city == _guestCity) _snapshot = cached;
      }
      if (!silent) _error = e;
    } finally {
      if (mine == _generation) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  List<String> get _recentOfGuest => _isGuest() ? _guestRecent?.guestRecent ?? const [] : const [];

  Future<HomeData> _fetch(String lang) async {
    final city = _guestCity;
    final api = _api;
    final recent = _recentOfGuest;
    Future<HomeData> read(String? city) {
      if (api is HomeBrowseApi && recent.isNotEmpty) return api.homeWithRecent(lang, city, recent);
      return city != null && api is GuestHomeApi ? api.homeInCity(lang, city) : api.home(lang);
    }

    if (city == null) return read(null);
    try {
      return await read(city);
    } on BookingApiException catch (e) {
      if (e.code != 'city_not_found') rethrow;
      await _guestCities!.setGuestCity(null);
      return read(null);
    }
  }

  /// [citySlug], asking Home first when nothing has said it yet.
  Future<String?> knownCity() async {
    await null; // callers may be inside a build
    if (citySlug == null) await refresh();
    return citySlug;
  }

  /// Applies a city the picker has saved: it counts at once, whether or not Home can be reloaded, and the
  /// previous city's content is not shown under it.
  Future<void> selectCity(CityOption city) async {
    _snapshot = null;
    _chosen = city;
    if (_data?.city.slug != city.slug) _data = null;
    if (_isGuest()) await _guestCities?.setGuestCity(city.slug);
    await refresh();
  }

  /// A guest signed in: what is on screen was answered for the guest, so ask again for the account.
  void sessionStarted() {
    _chosen = null;
    _cityOfPreviousSession = true;
    final lang = _lang;
    if (lang != null) unawaited(load(lang));
  }

  HomeBrowseApi? get _browse => _api is HomeBrowseApi ? _api : null;

  /// One block in full, for the "All" screen; null when this build's backend cannot page it.
  Future<HomeSectionPage>? section(String key, {required String lang, required int page}) =>
      _browse?.section(key, lang: lang, city: citySlug, page: page, recent: _recentOfGuest);

  Future<HomeMasterProfile>? master(String id, {required String lang}) => _browse?.master(id, lang: lang, city: citySlug);

  /// A service was opened: remembered for "recently viewed", on the phone for a guest. Never disturbs what the user is doing.
  Future<void> viewed(String serviceId) async {
    try {
      if (_isGuest()) {
        await _guestRecent?.addGuestRecent(serviceId);
      } else {
        await _browse?.recordView(serviceId);
      }
    } on Object {
      // History is a convenience: a failure to record it is not worth an error message.
    }
  }

  /// Marks or unmarks a master; shown at once and put back when the server refuses.
  Future<bool> setMasterFavorite(String masterId, bool favorite) async {
    final api = _browse;
    if (api == null) return false;
    final epoch = _epoch;
    _data = _data?.withMasterFavorite(masterId, favorite);
    notifyListeners();
    try {
      await api.setMasterFavorite(masterId, favorite);
      return true;
    } on Object {
      if (epoch != _epoch) return false;
      _data = _data?.withMasterFavorite(masterId, !favorite);
      _favoriteFailed = true;
      notifyListeners();
      return false;
    }
  }

  /// One catalog service, for opening it from a card or a banner.
  Future<ServiceOffer> service(String id) => _api.service(id);

  Future<void> refresh() => load(_lang ?? 'ru');

  /// Optimistic favourite toggle. Writes are serialized per service and coalesced to the latest tap, so the server always ends with
  /// what the user last chose; a failure restores the last value the server confirmed (never an older tap's value).
  Future<void> toggleFavorite(String serviceId, {bool? current}) async {
    final d = _data;
    // A service that is not in the popular list (opened from the catalog or a banner) passes the value its screen shows.
    // The screen that passes [current] shows the freshest server value, so it wins over Home's possibly older cached copy.
    final shown = current ?? d?.favoriteOf(serviceId);
    if (shown == null) return;
    final wanted = !shown;
    // With no write in flight, what the screen shows is the best known server state: rebase on it (a stale baseline would make the
    // drain think nothing changed and send nothing). While a write is in flight the existing confirmation is kept.
    if (current != null && !_inFlight.contains(serviceId)) {
      _confirmed[serviceId] = shown;
    } else {
      _confirmed.putIfAbsent(serviceId, () => shown);
    }
    _desired[serviceId] = wanted;
    _touched.add(serviceId);
    _latest[serviceId] = wanted;
    _set(serviceId, wanted);
    if (_inFlight.add(serviceId)) await _drain(serviceId, _epoch);
  }

  /// What the user last chose (or what the rollback restored) for [serviceId] since the current load began, so other screens that show
  /// the same service stay in step with the Home list. Null when nothing was toggled.
  bool? favoriteOverride(String serviceId) => _touched.contains(serviceId) || _inFlight.contains(serviceId) ? _latest[serviceId] : null;

  /// Bumped on sign-out: screens opened by the previous account must not apply their late answers.
  int get epoch => _epoch;

  Future<void> _drain(String id, int epoch) async {
    try {
      while (true) {
        final v = _desired[id];
        if (v == null || v == _confirmed[id]) break;
        try {
          await _api.setFavorite(id, v);
        } on Object {
          if (epoch != _epoch) return; // another account is signed in now: this failure is not theirs
          final back = _confirmed[id] ?? !v;
          _desired.remove(id);
          _latest[id] = back;
          _set(id, back);
          _favoriteFailed = true;
          notifyListeners();
          return;
        }
        if (epoch != _epoch) return;
        _confirmed[id] = v;
        if (_desired[id] == v) break;
      }
      _desired.remove(id);
    } finally {
      if (epoch == _epoch) _inFlight.remove(id);
    }
  }

  void _set(String id, bool favorite) {
    final d = _data;
    if (d != null) _data = d.withFavorites({id: favorite});
    notifyListeners();
  }

  void clear() {
    _generation++;
    _snapshot = null;
    _epoch++;
    _favoriteFailed = false;
    _confirmed.clear();
    _desired.clear();
    _latest.clear();
    _touched.clear();
    _inFlight.clear();
    _data = null;
    _chosen = null;
    _cityOfPreviousSession = false;
    _error = null;
    _loading = false;
    notifyListeners();
  }
}
