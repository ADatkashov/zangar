import 'package:material_ui/material_ui.dart';

import 'wire_en.dart';
import 'wire_kk.dart';
import 'wire_ru.dart';

/// RU / KK / EN strings of the screens wired to the paged orders, specialist requests/profile and review complaints/analytics
/// backends. Kept apart from `Strings` (lead-owned); RU is the fallback and a missing key returns the key.
class WireStrings {
  const WireStrings(this.lang);
  final String lang;

  static const _t = <String, Map<String, String>>{'ru': wireRu, 'kk': wireKk, 'en': wireEn};

  static WireStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return WireStrings(_t.containsKey(code) ? code : 'ru');
  }

  String operator [](String key) => _t[lang]?[key] ?? wireRu[key] ?? key;

  /// `{n}` placeholder substitution.
  String count(String key, Object n) => this[key].replaceAll('{n}', '$n');

  /// Localized wire value (`prefix.value`); an unknown value passes through.
  String wire(String prefix, String value) {
    final k = '$prefix.$value';
    final v = this[k];
    return v == k ? value : v;
  }
}

/// `dd.MM.yyyy HH:mm` in the device zone.
String wireStamp(DateTime t) {
  String p(int n) => n.toString().padLeft(2, '0');
  final l = t.toLocal();
  return '${p(l.day)}.${p(l.month)}.${l.year} ${p(l.hour)}:${p(l.minute)}';
}

/// [wireStamp] of a raw server timestamp; an unreadable value is shown as it came.
String wireIsoStamp(String iso) {
  final t = DateTime.tryParse(iso);
  return t == null ? iso : wireStamp(t);
}

String wireDate(DateTime t) {
  String p(int n) => n.toString().padLeft(2, '0');
  final l = t.toLocal();
  return '${p(l.day)}.${p(l.month)}.${l.year}';
}
