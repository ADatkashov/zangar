import 'package:material_ui/material_ui.dart';

import '../ui/plural.dart' show pluralForm;
import 'strings_en.dart';
import 'strings_kk.dart';
import 'strings_ru.dart';

/// RU / KK / EN texts of the Beauty workspace; Russian is the fallback.
class BeautyStrings {
  BeautyStrings(this.lang);
  final String lang;

  static BeautyStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return BeautyStrings(table.containsKey(code) ? code : 'ru');
  }

  String operator [](String key) => table[lang]?[key] ?? table['ru']![key] ?? key;

  /// `<base>One|Few|Many` with `{n}` filled.
  String plural(String base, int n) => this['$base${pluralForm(lang, n)}'].replaceAll('{n}', '$n');

  String status(String status) => this['status_$status'];

  /// A refusal code of the server in words.
  String error(String code) => table['ru']!.containsKey('err_$code') ? this['err_$code'] : this['err_generic'];

  static const table = <String, Map<String, String>>{'ru': beautyProRu, 'kk': beautyProKk, 'en': beautyProEn};
}
