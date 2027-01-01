import 'package:material_ui/material_ui.dart';

import 'localization/applications.dart';
import 'localization/beauty_en.dart';
import 'localization/beauty_kk.dart';
import 'localization/beauty_ru.dart';
import 'localization/directory.dart';
import 'localization/catalog.dart';
import 'localization/finance.dart';
import 'localization/infrastructure.dart';
import 'localization/analytics.dart';
import 'localization/events.dart';
import 'localization/marketing.dart';
import 'localization/orders.dart';
import 'localization/support.dart';
import 'localization/account.dart';
import 'localization/common.dart';
import 'localization/v2.dart';
import 'localization/shell_loc.dart';

/// RU / KK / EN. Russian is the fallback (the product's first language).
class Strings {
  Strings(this.lang);
  final String lang;

  static Strings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return Strings(_t.containsKey(code) ? code : 'ru');
  }

  String operator [](String key) => _t[lang]?[key] ?? _t['ru']![key] ?? key;

  /// Bottom-bar label: a `<key>Short` variant when one exists (the bar has no room for two lines), else the full label.
  String nav(String key) {
    final short = this['${key}Short'];
    return short == '${key}Short' ? this[key] : short;
  }

  static const _t = <String, Map<String, String>>{
    'ru': {
      ...applicationsRu,
      ...directoryRu,
      ...catalogRu,
      ...financeRu,
      ...infrastructureRu,
      ...analyticsRu,
      ...eventsRu,
      ...marketingRu,
      ...ordersRu,
      ...supportRu,
      ...accountRu,
      ...commonRu,
      ...beautyRu,
      ...v2Ru,
      ...shellRu,
    },
    'kk': {
      ...applicationsKk,
      ...directoryKk,
      ...catalogKk,
      ...financeKk,
      ...infrastructureKk,
      ...analyticsKk,
      ...eventsKk,
      ...marketingKk,
      ...ordersKk,
      ...supportKk,
      ...accountKk,
      ...commonKk,
      ...beautyKk,
      ...v2Kk,
      ...shellKk,
    },
    'en': {
      ...applicationsEn,
      ...directoryEn,
      ...catalogEn,
      ...financeEn,
      ...infrastructureEn,
      ...analyticsEn,
      ...eventsEn,
      ...marketingEn,
      ...ordersEn,
      ...supportEn,
      ...accountEn,
      ...commonEn,
      ...beautyEn,
      ...v2En,
      ...shellEn,
    },
  };
}

const monthsRu = [
  'янв',
  'фев',
  'мар',
  'апр',
  'мая',
  'июн',
  'июл',
  'авг',
  'сен',
  'окт',
  'ноя',
  'дек',
];
const monthsKk = [
  'қаң',
  'ақп',
  'нау',
  'сәу',
  'мам',
  'мау',
  'шіл',
  'там',
  'қыр',
  'қаз',
  'қар',
  'жел',
];
const monthsEn = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Localized label for a payment-intent status wire value; unknown values pass through.
String paymentStatusLabel(Strings s, String status) => switch (status) {
      'created' => s['finStCreated'],
      'processing' => s['finStProcessing'],
      'succeeded' => s['finStSucceeded'],
      'failed' => s['finStFailed'],
      'cancelled' => s['finStCancelled'],
      'refunded' => s['finStRefunded'],
      'partially_refunded' => s['finStPartiallyRefunded'],
      _ => status,
    };

String formatWhen(String lang, DateTime t) {
  final m = (lang == 'kk'
      ? monthsKk
      : lang == 'en'
      ? monthsEn
      : monthsRu)[t.month - 1];
  String p(int n) => n.toString().padLeft(2, '0');
  return '${t.day} $m, ${p(t.hour)}:${p(t.minute)}';
}
