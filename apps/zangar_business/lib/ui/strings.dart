import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'localization/notifications.dart';
import 'localization/payments.dart';
import 'localization/catalog.dart';
import 'localization/company.dart';
import 'localization/team.dart';
import 'localization/disputes.dart';
import 'localization/schedule.dart';
import 'localization/estimates.dart';
import 'localization/finance.dart';
import 'localization/marketing.dart';
import 'localization/order_status.dart';
import 'localization/orders.dart';
import 'localization/work_report.dart';
import 'localization/common.dart';
import 'localization/service_lifecycle.dart';
import 'strings_biz.dart';

/// RU / KK / EN. Russian is the fallback (the product's first language).
class Strings {
  Strings(this.lang);
  final String lang;

  static Strings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return Strings(_t.containsKey(code) ? code : 'ru');
  }

  String operator [](String key) => _t[lang]?[key] ?? bizStrings[lang]?[key] ?? _t['ru']![key] ?? bizStrings['ru']![key] ?? key;

  /// All keys of one language's table (main dictionary plus the biz additions); used by the i18n audit test.
  static Set<String> tableKeys(String lang) => tableEntries(lang).keys.toSet();

  static Map<String, String> tableEntries(String lang) => {..._t[lang]!, ...?bizStrings[lang]};

  static const _t = <String, Map<String, String>>{
    'ru': {
      ...notificationsRu,
      ...catalogRu,
      ...serviceLifecycleRu,
      ...companyRu,
      ...teamRu,
      ...disputesRu,
      ...scheduleRu,
      ...estimatesRu,
      ...financeRu,
      ...ordersRu,
      ...orderStatusRu,
      ...workReportRu,
      ...commonRu,
      ...paymentsRu,
      ...marketingRu,
    },
    'kk': {
      ...notificationsKk,
      ...catalogKk,
      ...serviceLifecycleKk,
      ...companyKk,
      ...teamKk,
      ...disputesKk,
      ...scheduleKk,
      ...estimatesKk,
      ...financeKk,
      ...ordersKk,
      ...orderStatusKk,
      ...workReportKk,
      ...commonKk,
      ...paymentsKk,
      ...marketingKk,
    },
    'en': {
      ...notificationsEn,
      ...catalogEn,
      ...serviceLifecycleEn,
      ...companyEn,
      ...teamEn,
      ...disputesEn,
      ...scheduleEn,
      ...estimatesEn,
      ...financeEn,
      ...ordersEn,
      ...orderStatusEn,
      ...workReportEn,
      ...commonEn,
      ...paymentsEn,
      ...marketingEn,
    },
  };
}

const monthsRu = ['янв', 'фев', 'мар', 'апр', 'мая', 'июн', 'июл', 'авг', 'сен', 'окт', 'ноя', 'дек'];
const monthsKk = ['қаң', 'ақп', 'нау', 'сәу', 'мам', 'мау', 'шіл', 'там', 'қыр', 'қаз', 'қар', 'жел'];
const monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const monthsFullRu = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];
const monthsFullKk = ['қаңтар', 'ақпан', 'наурыз', 'сәуір', 'мамыр', 'маусым', 'шілде', 'тамыз', 'қыркүйек', 'қазан', 'қараша', 'желтоқсан'];
const monthsFullEn = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const weekdaysFullRu = ['Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'];
const weekdaysFullKk = ['Дүйсенбі', 'Сейсенбі', 'Сәрсенбі', 'Бейсенбі', 'Жұма', 'Сенбі', 'Жексенбі'];
const weekdaysFullEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const weekdaysRu = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];
const weekdaysKk = ['дс', 'сс', 'ср', 'бс', 'жм', 'сн', 'жс'];
const weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "4 услуги" / "1 услуга" / "5 услуг" (no plural suffix after a Kazakh numeral).
String serviceCountText(String lang, int n) {
  final word = switch (lang) {
    'en' => n == 1 ? 'service' : 'services',
    'kk' => 'қызмет',
    _ => n % 10 == 1 && n % 100 != 11
        ? 'услуга'
        : n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20)
            ? 'услуги'
            : 'услуг',
  };
  return '$n $word';
}

/// "1 отзыв" / "2 отзыва" / "5 отзывов" (Kazakh and English as in the dictionary).
String reviewCountText(String lang, int n) {
  final word = switch (lang) {
    'en' => n == 1 ? 'review' : 'reviews',
    'kk' => 'пікір',
    _ => n % 10 == 1 && n % 100 != 11
        ? 'отзыв'
        : n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20)
            ? 'отзыва'
            : 'отзывов',
  };
  return '$n $word';
}

/// "12 дек, сб" for the day header of the summary screen.
String formatDay(String lang, DateTime t) {
  final month = (lang == 'kk' ? monthsKk : lang == 'en' ? monthsEn : monthsRu)[t.month - 1];
  final weekday = (lang == 'kk' ? weekdaysKk : lang == 'en' ? weekdaysEn : weekdaysRu)[t.weekday - 1];
  return '${t.day} $month, $weekday';
}

/// Slot with its duration snapshot as a range (refs 17/18): «Сегодня, 15:00 – 17:00»
/// when the order falls today, else the formatted day. Without a duration the
/// single start time is shown — an end is never invented.
String formatSlotRange(Strings s, DateTime slot, int? slotMinutes) {
  if (slotMinutes == null || slotMinutes <= 0) return formatWhen(s.lang, slot);
  String p(int n) => n.toString().padLeft(2, '0');
  final now = CityTime.now();
  final dayPart = slot.year == now.year && slot.month == now.month && slot.day == now.day ? s['todayWord'] : formatDay(s.lang, slot);
  final end = slot.add(Duration(minutes: slotMinutes));
  return '$dayPart, ${p(slot.hour)}:${p(slot.minute)} – ${p(end.hour)}:${p(end.minute)}';
}

/// «Сегодня, 16:42» / «Вчера, 18:27» for recent timestamps (ref 31 dispute
/// cards); older dates fall back to [formatWhen].
String formatDayTime(Strings s, DateTime t) {
  String p(int n) => n.toString().padLeft(2, '0');
  final now = CityTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = today.difference(day).inDays;
  final time = '${p(t.hour)}:${p(t.minute)}';
  if (diff == 0) return '${s['todayWord']}, $time';
  if (diff == 1) return '${s['yesterdayWord']}, $time';
  return formatWhen(s.lang, t);
}

/// Service duration as the mocks phrase it («до 1 часа», refs 39/40) from the
/// stored slot length; whole hours use the localized hour word, the rest
/// falls back to hours+minutes. Zero/negative renders as an em dash.
String formatServiceDuration(Strings s, int slotMinutes) {
  if (slotMinutes <= 0) return '—';
  final h = slotMinutes ~/ 60;
  final m = slotMinutes % 60;
  return switch (s.lang) {
    'kk' => m == 0 ? '${s['svcUpTo']} $h сағ' : '${s['svcUpTo']} $h сағ $m мин',
    'en' => m == 0 ? '${s['svcUpTo']} $h ${h == 1 ? 'hour' : 'hours'}' : '${s['svcUpTo']} $h h $m min',
    _ => m == 0
        ? '${s['svcUpTo']} $h ${_hourWordRu(h)}'
        : h == 0
            ? '${s['svcUpTo']} $m мин'
            : '${s['svcUpTo']} $h ч $m мин',
  };
}

String _hourWordRu(int h) => h % 10 == 1 && h % 100 != 11 ? 'часа' : h % 10 >= 2 && h % 10 <= 4 && (h % 100 < 10 || h % 100 >= 20) ? 'часа' : 'часов';

String formatWhen(String lang, DateTime t) {
  final m = (lang == 'kk' ? monthsKk : lang == 'en' ? monthsEn : monthsRu)[t.month - 1];
  String p(int n) => n.toString().padLeft(2, '0');
  return '${t.day} $m, ${p(t.hour)}:${p(t.minute)}';
}
