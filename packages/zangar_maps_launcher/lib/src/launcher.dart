import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart' as url_launcher;

import 'destination.dart';
import 'nav_app.dart';

/// OS boundary, replaced by a fake in tests.
abstract class MapLinks {
  Future<bool> canOpen(Uri uri);
  Future<bool> open(Uri uri);
}

class UrlLauncherMapLinks implements MapLinks {
  const UrlLauncherMapLinks();

  @override
  Future<bool> canOpen(Uri uri) => url_launcher.canLaunchUrl(uri);

  @override
  Future<bool> open(Uri uri) => url_launcher.launchUrl(uri, mode: url_launcher.LaunchMode.externalApplication);
}

/// Where the remembered navigator lives. Each app adapts its existing settings store.
abstract class NavigatorChoiceStore {
  static const key = 'zangar.settings.navigator';

  Future<String?> read(String key);

  /// A `null` [value] forgets the choice.
  Future<void> write(String key, String? value);
}

class _MemoryStore implements NavigatorChoiceStore {
  final _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String? value) async => value == null ? _values.remove(key) : _values[key] = value;
}

/// The seam for external navigation. A full map provider can later be added by replacing this class in
/// [MapsScope] without touching the screens.
class MapsLauncher extends ChangeNotifier {
  MapsLauncher({NavigatorChoiceStore? store, this.links = const UrlLauncherMapLinks(), this._platform, this._isWeb = kIsWeb})
      : _store = store ?? _MemoryStore();

  final MapLinks links;
  final NavigatorChoiceStore _store;
  final TargetPlatform? _platform;
  final bool _isWeb;

  TargetPlatform get platform => _platform ?? defaultTargetPlatform;

  /// Navigators that exist on this platform. Empty in a browser: only web maps work there.
  List<NavApp> get supported => _isWeb ? const [] : [for (final a in NavApp.values) if (a.supports(platform)) a];

  /// Installed navigators, asked from the OS every time (the user may install one meanwhile).
  Future<List<NavApp>> installed() async {
    final found = <NavApp>[];
    for (final app in supported) {
      if (await _safely(() => links.canOpen(app.probe(platform)))) found.add(app);
    }
    return found;
  }

  Future<NavApp?> preferred() async {
    try {
      return NavApp.byName(await _store.read(NavigatorChoiceStore.key));
    } on Object {
      return null; // A broken store only means "ask again".
    }
  }

  Future<void> setPreferred(NavApp? app) async {
    try {
      await _store.write(NavigatorChoiceStore.key, app?.name);
    } on Object {
      // Not remembering is acceptable; failing the navigation is not.
    }
    notifyListeners();
  }

  Future<bool> openApp(NavApp app, MapAction action, MapDestination to) =>
      _safely(() => links.open(app.appUri(action, to, platform)));

  Future<bool> openWeb(NavApp app, MapAction action, MapDestination to) => _safely(() => links.open(app.webUri(action, to)));

  static Future<bool> _safely(Future<bool> Function() call) async {
    try {
      return await call();
    } on Object {
      return false;
    }
  }
}
