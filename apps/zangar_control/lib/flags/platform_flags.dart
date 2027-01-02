import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import 'flags_api.dart';

/// The platform flags of the console, loaded after sign-in. The section is hidden when this build or BFF has no flag
/// service (404) or the token may not read it (403); any other failure keeps it, so an outage reads as an outage.
class PlatformFlags extends ChangeNotifier {
  PlatformFlags(this.api);

  final FlagsApi api;
  List<PlatformFlag>? items;
  BeautyException? error;
  int _generation = 0;

  bool get available =>
      items != null || (error != null && error!.code != 'http_404' && error!.code != 'http_403' && error!.code != 'forbidden');

  Future<void> load() async {
    final generation = ++_generation;
    error = null;
    List<PlatformFlag>? loaded;
    BeautyException? failure;
    try {
      loaded = await api.list();
    } on BeautyException catch (e) {
      failure = e;
    }
    if (generation != _generation) return;
    items = loaded;
    error = failure;
    notifyListeners();
  }

  void reset() {
    _generation++;
    items = null;
    error = null;
    notifyListeners();
  }

  /// Reads the list again afterwards, so the switch shows what the service holds.
  Future<void> set(String key, bool enabled) async {
    try {
      await api.set(key, enabled);
    } finally {
      await load();
    }
  }
}
