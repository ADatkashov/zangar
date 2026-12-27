import 'package:material_ui/material_ui.dart';

import 'admin_en.dart';
import 'admin_kk.dart';
import 'admin_ru.dart';

/// RU / KK / EN strings of the administrators and client-card screens. Kept apart from `Strings`
/// (lead-owned) so this area registers nothing there; RU is the fallback, a missing key returns the key.
class AdminStrings {
  const AdminStrings(this.lang);
  final String lang;

  static const _t = <String, Map<String, String>>{
    'ru': adminRu,
    'kk': adminKk,
    'en': adminEn,
  };

  static AdminStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return AdminStrings(_t.containsKey(code) ? code : 'ru');
  }

  String operator [](String key) => _t[lang]?[key] ?? adminRu[key] ?? key;

  /// `{name}` placeholder substitution.
  String named(String key, String name) => this[key].replaceAll('{name}', name);

  /// Localized role label; an unknown wire value passes through.
  String role(String code) {
    final k = 'role.$code';
    return this[k] == k ? code : this[k];
  }

  String action(String code) {
    final k = 'act.$code';
    return this[k] == k ? code : this[k];
  }
}
