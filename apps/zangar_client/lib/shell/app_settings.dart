import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';

import '../home/offline_categories.dart';
import 'city_api.dart' show GuestCityStore, GuestRecentStore;

/// Theme and language chosen by the user. Persisted in the same keystore-backed [SecureStore] as the session (non-secret values,
/// but no second storage mechanism is introduced). Without a store (tests) the choice lives only for the running app.
class AppSettings extends ChangeNotifier implements GuestCityStore, GuestRecentStore {
  AppSettings({this._store});

  static const themeKey = 'zangar.settings.theme';
  static const langKey = 'zangar.settings.lang';
  static const welcomeKey = 'zangar.settings.welcome_seen';
  static const guestCityKey = 'zangar.settings.guest_city';
  static const guestRecentKey = 'zangar.settings.guest_recent';
  static const guestRecentMax = 20;
  static const languages = ['ru', 'kk', 'en'];

  final SecureStore? _store;
  late final offlineCategories = OfflineCategories(_store);
  ThemeMode _theme = ThemeMode.system;
  Locale? _locale;
  bool _welcomeSeen = false;
  String? _guestCity;
  List<String> _guestRecent = const [];

  /// The city a guest chose on this phone. A signed-in user's city lives in the server profile instead and is
  /// never written here, so one account's city cannot reach another.
  @override
  String? get guestCity => _guestCity;

  @override
  List<String> get guestRecent => _guestRecent;

  @override
  Future<void> addGuestRecent(String serviceId) async {
    _guestRecent = [serviceId, ..._guestRecent.where((id) => id != serviceId)].take(guestRecentMax).toList();
    await _store?.write(guestRecentKey, _guestRecent.join(','));
  }

  /// Whether a real store backs these settings (the production app). The welcome carousel gates on this so
  /// store-less test harnesses keep landing straight on the sign-in screen.
  bool get hasStore => _store != null;
  bool get welcomeSeen => _welcomeSeen;

  ThemeMode get themeMode => _theme;

  /// `null` follows the phone's language (Russian when the phone uses an unsupported one).
  Locale? get locale => _locale;

  Future<void> load() async {
    final s = _store;
    if (s == null) return;
    try {
      final t = await s.read(themeKey);
      final l = await s.read(langKey);
      _theme = ThemeMode.values.firstWhere((m) => m.name == t, orElse: () => ThemeMode.system);
      _locale = languages.contains(l) ? Locale(l!) : null;
      _welcomeSeen = await s.read(welcomeKey) == '1';
      _guestCity = await s.read(guestCityKey);
      _guestRecent = (await s.read(guestRecentKey))?.split(',').where((id) => id.isNotEmpty).take(guestRecentMax).toList() ?? const [];
      notifyListeners();
    } on Object {
      // A broken store must not stop the app: defaults stay.
    }
  }

  Future<void> setTheme(ThemeMode mode) async {
    _theme = mode;
    notifyListeners();
    await _store?.write(themeKey, mode.name);
  }

  Future<void> setWelcomeSeen() async {
    _welcomeSeen = true;
    notifyListeners();
    await _store?.write(welcomeKey, '1');
  }

  @override
  Future<void> setGuestCity(String? slug) async {
    _guestCity = slug;
    notifyListeners();
    slug == null ? await _store?.delete(guestCityKey) : await _store?.write(guestCityKey, slug);
  }

  Future<void> setLanguage(String code) async {
    if (!languages.contains(code)) return;
    _locale = Locale(code);
    notifyListeners();
    await _store?.write(langKey, code);
  }
}
