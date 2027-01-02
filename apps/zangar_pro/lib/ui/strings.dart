import 'package:material_ui/material_ui.dart';

import 'localization/income.dart';
import 'localization/a11y.dart';
import 'localization/account.dart';
import 'localization/dashboard.dart';
import 'localization/notifications.dart';
import 'localization/payment.dart';
import 'localization/evidence.dart';
import 'localization/estimates.dart';
import 'localization/support.dart';
import 'localization/schedule.dart';
import 'localization/sharing.dart';
import 'localization/time_off.dart';
import 'localization/work_report.dart';
import 'localization/job_list.dart';
import 'localization/job_actions.dart';
import 'localization/customer.dart';
import 'localization/common.dart';
import 'strings_design.dart';

/// RU / KK / EN. Russian is the fallback (the product's first language).
class Strings {
  Strings(this.lang);
  final String lang;

  static Strings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return Strings(_t.containsKey(code) ? code : 'ru');
  }

  /// One language's merged table (RU/KK/EN parity test).
  static Map<String, String> table(String lang) => {
    ...?proDesignStrings[lang],
    ...?_t[lang],
  };

  String operator [](String key) =>
      _t[lang]?[key] ??
      proDesignStrings[lang]?[key] ??
      _t['ru']![key] ??
      proDesignStrings['ru']![key] ??
      key;

  static const _t = <String, Map<String, String>>{
    'ru': {
      ...accountRu,
      ...dashboardRu,
      ...notificationsRu,
      ...paymentRu,
      ...incomeRu,
      ...evidenceRu,
      ...estimatesRu,
      ...supportRu,
      ...scheduleRu,
      ...jobListRu,
      ...jobActionsRu,
      ...customerRu,
      ...commonRu,
      ...a11yRu,
      ...sharingRu,
      ...timeOffRu,
      ...workReportRu,
    },
    'kk': {
      ...accountKk,
      ...dashboardKk,
      ...notificationsKk,
      ...paymentKk,
      ...incomeKk,
      ...evidenceKk,
      ...estimatesKk,
      ...supportKk,
      ...scheduleKk,
      ...jobListKk,
      ...jobActionsKk,
      ...customerKk,
      ...commonKk,
      ...a11yKk,
      ...sharingKk,
      ...timeOffKk,
      ...workReportKk,
    },
    'en': {
      ...accountEn,
      ...dashboardEn,
      ...notificationsEn,
      ...paymentEn,
      ...incomeEn,
      ...evidenceEn,
      ...estimatesEn,
      ...supportEn,
      ...scheduleEn,
      ...jobListEn,
      ...jobActionsEn,
      ...customerEn,
      ...commonEn,
      ...a11yEn,
      ...sharingEn,
      ...timeOffEn,
      ...workReportEn,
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

String formatWhen(String lang, DateTime t) {
  final m = (lang == 'kk'
      ? monthsKk
      : lang == 'en'
      ? monthsEn
      : monthsRu)[t.month - 1];
  String p(int n) => n.toString().padLeft(2, '0');
  return '${t.day} $m, ${p(t.hour)}:${p(t.minute)}';
}

/// Day and month without the time (schedule headers).
String formatDay(String lang, DateTime t) {
  final m = (lang == 'kk'
      ? monthsKk
      : lang == 'en'
      ? monthsEn
      : monthsRu)[t.month - 1];
  return '${t.day} $m';
}

const monthsRuLong = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];
const monthsKkLong = [
  'қаңтар',
  'ақпан',
  'наурыз',
  'сәуір',
  'мамыр',
  'маусым',
  'шілде',
  'тамыз',
  'қыркүйек',
  'қазан',
  'қараша',
  'желтоқсан',
];
const monthsEnLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// «14:00 – 16:00» when the server sent the slot end, start only otherwise
/// (schedule/job time rows, refs 11/57/58).
String formatTimeRange(DateTime start, DateTime? end) {
  String p(int n) => n.toString().padLeft(2, '0');
  final s = '${p(start.hour)}:${p(start.minute)}';
  if (end == null ||
      end.day != start.day ||
      end.month != start.month ||
      end.year != start.year) {
    return s;
  }
  return '$s – ${p(end.hour)}:${p(end.minute)}';
}

/// [formatWhen] with the end time appended when the slot ends the same day
/// (job detail date facts, refs 21/31: «15 янв, 14:00 – 16:00»).
String formatSlotRange(String lang, DateTime start, DateTime? end) {
  if (end == null ||
      end.day != start.day ||
      end.month != start.month ||
      end.year != start.year) {
    return formatWhen(lang, start);
  }
  String p(int n) => n.toString().padLeft(2, '0');
  final m = (lang == 'kk'
      ? monthsKk
      : lang == 'en'
      ? monthsEn
      : monthsRu)[start.month - 1];
  return '${start.day} $m, ${p(start.hour)}:${p(start.minute)} – ${p(end.hour)}:${p(end.minute)}';
}

/// Day with the full month name (schedule date headers, refs 57/59: «11 декабря»).
String formatDayLong(String lang, DateTime t) {
  final m = (lang == 'kk'
      ? monthsKkLong
      : lang == 'en'
      ? monthsEnLong
      : monthsRuLong)[t.month - 1];
  return '${t.day} $m';
}

const weekdaysRu = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
const weekdaysKk = ['Дс', 'Сс', 'Ср', 'Бс', 'Жм', 'Сб', 'Жк'];
const weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Short weekday name (Monday = 1, as in [DateTime.weekday]).
String weekdayShort(String lang, int weekday) => (lang == 'kk'
    ? weekdaysKk
    : lang == 'en'
    ? weekdaysEn
    : weekdaysRu)[weekday - 1];

const monthsRuNom = [
  'Январь',
  'Февраль',
  'Март',
  'Апрель',
  'Май',
  'Июнь',
  'Июль',
  'Август',
  'Сентябрь',
  'Октябрь',
  'Ноябрь',
  'Декабрь',
];

/// Month + year header for the schedule month grid (ref 56: «Декабрь 2026»).
String monthLabel(String lang, DateTime t) {
  final m = (lang == 'kk'
      ? monthsKkLong
      : lang == 'en'
      ? monthsEnLong
      : monthsRuNom)[t.month - 1];
  return '${m[0].toUpperCase()}${m.substring(1)} ${t.year}';
}
