import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show HapticFeedback;

/// Shared, deliberately small haptic vocabulary for all ZANGAR apps.
///
/// Uses Flutter's [HapticFeedback] (no plugin). On Android that is `View.performHapticFeedback`, which the OS suppresses when
/// the user turned touch feedback off; on iOS the system taptic engine decides. Flutter has no "success"/"error" haptic
/// types, so they map to a medium and a heavy impact. Calls are fire-and-forget, never throw, and are coalesced: a second
/// haptic within [minGap] is dropped so rapid taps or stacked events never buzz repeatedly.
///
/// Use sparingly: a user-initiated toggle ([selection]), a confirmed important action ([success]) or a visible failure
/// ([error]). Never on scroll, load, polling or background events.
abstract final class ZHaptics {
  static const minGap = Duration(milliseconds: 150);
  static DateTime? _last;

  /// A state toggle the user just made (favourite on/off, switch).
  static void selection() => _fire(HapticFeedback.selectionClick);

  /// An important action was accepted (e.g. the order was placed).
  static void success() => _fire(HapticFeedback.mediumImpact);

  /// The action was refused or failed and the user is shown why.
  static void error() => _fire(HapticFeedback.heavyImpact);

  static void _fire(Future<void> Function() call) {
    final now = DateTime.now();
    final last = _last;
    if (last != null && now.difference(last) < minGap) return;
    _last = now;
    try {
      call().catchError((Object _) {});
    } on Object {
      // Haptics are best effort (no vibrator, test binding, unsupported platform).
    }
  }

  @visibleForTesting
  static void resetForTest() => _last = null;
}
