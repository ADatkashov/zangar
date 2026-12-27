import 'package:flutter/foundation.dart';

import 'consent_api.dart';

/// State of the marketing consent screen. A change is shown at once and sent to the server; a refusal puts the
/// previous value back (`saveFailed`). Only one change is in flight at a time, so the screen cannot race itself.
class ConsentController extends ChangeNotifier {
  ConsentController(this._api);

  final ConsentApi _api;

  MarketingConsent? value;
  bool loading = true;
  bool failed = false;
  bool saving = false;
  bool saveFailed = false;
  bool _disposed = false;

  void _touch() {
    if (!_disposed) notifyListeners();
  }

  void ackSaveFailure() {
    saveFailed = false;
  }

  Future<void> load() async {
    loading = value == null;
    failed = false;
    _touch();
    try {
      final v = await _api.consent();
      if (_disposed) return;
      value = v;
    } on Object {
      if (_disposed) return;
      if (value == null) failed = true;
    }
    loading = false;
    _touch();
  }

  Future<void> setPush(bool on) => _save((c) => c.copyWith(push: on), () => _api.updateConsent(push: on));

  Future<void> setQuietHours(int startMinute, int endMinute) => _save(
        (c) => c.copyWith(quietStartMinute: startMinute, quietEndMinute: endMinute),
        () => _api.updateConsent(quietStartMinute: startMinute, quietEndMinute: endMinute),
      );

  Future<void> setMaxPerWeek(int n) => _save((c) => c.copyWith(maxPerWeek: n.clamp(0, 7)), () => _api.updateConsent(maxPerWeek: n.clamp(0, 7)));

  Future<void> _save(MarketingConsent Function(MarketingConsent) change, Future<MarketingConsent> Function() send) async {
    final before = value;
    if (before == null || saving) return;
    saving = true;
    saveFailed = false;
    value = change(before);
    _touch();
    try {
      final stored = await send();
      if (!_disposed) value = stored;
    } on Object {
      if (!_disposed) {
        value = before;
        saveFailed = true;
      }
    } finally {
      saving = false;
      _touch();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
