import 'package:material_ui/material_ui.dart';

import 'trust_en.dart';
import 'trust_kk.dart';
import 'trust_ru.dart';
import 'verification_strings.dart';

/// RU / KK / EN words of the Security & Trust section; RU is the fallback and an unknown wire value passes through.
class TrustStrings {
  const TrustStrings(this.lang);
  final String lang;

  static const _t = <String, Map<String, String>>{'ru': trustRu, 'kk': trustKk, 'en': trustEn};

  static TrustStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return TrustStrings(_t.containsKey(code) ? code : 'ru');
  }

  String operator [](String key) => _t[lang]?[key] ?? verificationWords[lang]?[key] ?? trustRu[key] ?? key;

  /// Replaces every `{name}` of the text.
  String fill(String key, Map<String, Object> values) {
    var text = this[key];
    for (final e in values.entries) {
      text = text.replaceAll('{${e.key}}', '${e.value}');
    }
    return text;
  }

  Map<String, String> options(Iterable<String> codes) => {for (final c in codes) c: this[c]};
}
