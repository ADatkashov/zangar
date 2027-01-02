import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime;

/// One flag of the platform feature-flags service (ADR-023).
class PlatformFlag {
  const PlatformFlag(this.key, this.enabled, this.updatedAt);
  final String key;
  final bool enabled;
  final DateTime? updatedAt;

  static PlatformFlag fromJson(Map<String, dynamic> j) =>
      PlatformFlag(j['key'] as String, j['enabled'] == true, CityTime.tryParse(j['updatedAt'] as String?));
}

/// `/api/v1/control/feature-flags`. The transport and its error type are the generic ones of the Beauty package.
class FlagsApi {
  FlagsApi({required String baseUrl, required BeautySend send, Duration timeout = const Duration(seconds: 100)})
      : _t = BeautyTransport(baseUrl: baseUrl, send: send, timeout: timeout);

  final BeautyTransport _t;

  Future<List<PlatformFlag>> list() => _t.list('/control/feature-flags', PlatformFlag.fromJson);

  /// Audited by the service in the same transaction.
  Future<void> set(String key, bool enabled) =>
      _t.call('PUT', '/control/feature-flags/${Uri.encodeComponent(key)}', body: {'enabled': enabled});
}
