import 'package:material_ui/material_ui.dart';

/// RU / KK / EN. Russian is the fallback (the product's first language).
class Strings {
  Strings(this.lang);
  final String lang;

  static Strings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return Strings(_t.containsKey(code) ? code : 'ru');
  }

  String operator [](String key) => _t[lang]?[key] ?? _t['ru']![key] ?? key;

  static const _t = <String, Map<String, String>>{
    'ru': {
      'appName': 'ZANGAR Control',
      'signInTitle': 'Вход для операторов',
      'signInBody': 'Войдите служебным аккаунтом с паролем и кодом подтверждения, чтобы разбирать обращения клиентов.',
      'signIn': 'Войти',
      'signingIn': 'Открываем вход…',
      'signInCancelled': 'Вход отменён.',
      'signInFailed': 'Не удалось войти. Проверьте интернет и повторите.',
      'sessionExpired': 'Сессия истекла. Войдите снова.',
      'signOut': 'Выйти',
      'queue': 'Обращения',
      'emptyTitle': 'Открытых обращений нет',
      'emptyBody': 'Новые обращения клиентов появятся здесь.',
      'loadFailedTitle': 'Не удалось загрузить обращения',
      'loadFailedBody': 'Проверьте интернет. Сервис может просыпаться — это занимает до минуты.',
      'forbiddenTitle': 'Нет доступа',
      'forbiddenBody': 'Этот аккаунт не имеет роли оператора Control.',
      'retry': 'Повторить',
      'refresh': 'Обновить',
      'reasonPrice': 'Цена',
      'reasonQuality': 'Качество работы',
      'reasonNoShow': 'Мастер не приехал',
      'reasonDamage': 'Повреждение',
      'reasonOther': 'Другое',
      'opened': 'Создано',
      'order': 'Заказ',
      'decisionTitle': 'Решение',
      'outcomeResolved': 'Решено в пользу клиента',
      'outcomeRejected': 'Отклонить обращение',
      'resolutionLabel': 'Пояснение для клиента',
      'resolutionRequired': 'Напишите пояснение.',
      'confirm': 'Принять решение',
      'decideFailed': 'Не удалось сохранить решение. Попробуйте ещё раз.',
      'alreadyDecided': 'Обращение уже решено. Список обновлён.',
    },
    'kk': {
      'appName': 'ZANGAR Control',
      'signInTitle': 'Оператор кіруі',
      'signInBody': 'Клиент өтініштерін қарау үшін құпиясөзі мен растау коды бар қызметтік аккаунтпен кіріңіз.',
      'signIn': 'Кіру',
      'signingIn': 'Кіруді ашамыз…',
      'signInCancelled': 'Кіру тоқтатылды.',
      'signInFailed': 'Кіру мүмкін болмады. Интернетті тексеріп, қайталаңыз.',
      'sessionExpired': 'Сессия аяқталды. Қайта кіріңіз.',
      'signOut': 'Шығу',
      'queue': 'Өтініштер',
      'emptyTitle': 'Ашық өтініштер жоқ',
      'emptyBody': 'Клиенттердің жаңа өтініштері осында шығады.',
      'loadFailedTitle': 'Өтініштер жүктелмеді',
      'loadFailedBody': 'Интернетті тексеріңіз. Сервис оянып жатқан болуы мүмкін — бір минутқа дейін.',
      'forbiddenTitle': 'Қолжетімсіз',
      'forbiddenBody': 'Бұл аккаунтта Control операторы рөлі жоқ.',
      'retry': 'Қайталау',
      'refresh': 'Жаңарту',
      'reasonPrice': 'Баға',
      'reasonQuality': 'Жұмыс сапасы',
      'reasonNoShow': 'Шебер келмеді',
      'reasonDamage': 'Бүліну',
      'reasonOther': 'Басқа',
      'opened': 'Құрылды',
      'order': 'Тапсырыс',
      'decisionTitle': 'Шешім',
      'outcomeResolved': 'Клиент пайдасына шешілді',
      'outcomeRejected': 'Өтінішті қабылдамау',
      'resolutionLabel': 'Клиентке түсініктеме',
      'resolutionRequired': 'Түсініктеме жазыңыз.',
      'confirm': 'Шешім қабылдау',
      'decideFailed': 'Шешім сақталмады. Қайталап көріңіз.',
      'alreadyDecided': 'Өтініш бұрын шешілген. Тізім жаңартылды.',
    },
    'en': {
      'appName': 'ZANGAR Control',
      'signInTitle': 'Operator sign-in',
      'signInBody': 'Sign in with your staff account (password and verification code) to review customer reports.',
      'signIn': 'Sign in',
      'signingIn': 'Opening sign-in…',
      'signInCancelled': 'Sign-in cancelled.',
      'signInFailed': 'Could not sign in. Check your connection and try again.',
      'sessionExpired': 'Your session expired. Sign in again.',
      'signOut': 'Sign out',
      'queue': 'Reports',
      'emptyTitle': 'No open reports',
      'emptyBody': 'New customer reports will appear here.',
      'loadFailedTitle': 'Could not load reports',
      'loadFailedBody': 'Check your connection. The service may be waking up, which can take up to a minute.',
      'forbiddenTitle': 'No access',
      'forbiddenBody': 'This account does not have the Control operator role.',
      'retry': 'Retry',
      'refresh': 'Refresh',
      'reasonPrice': 'Price',
      'reasonQuality': 'Quality of work',
      'reasonNoShow': 'The master did not come',
      'reasonDamage': 'Damage',
      'reasonOther': 'Other',
      'opened': 'Opened',
      'order': 'Order',
      'decisionTitle': 'Decision',
      'outcomeResolved': 'Resolved in the customer\'s favour',
      'outcomeRejected': 'Reject the report',
      'resolutionLabel': 'Explanation for the customer',
      'resolutionRequired': 'Write an explanation.',
      'confirm': 'Record decision',
      'decideFailed': 'Could not save the decision. Try again.',
      'alreadyDecided': 'This report is already decided. The list was refreshed.',
    },
  };
}

const monthsRu = ['янв', 'фев', 'мар', 'апр', 'мая', 'июн', 'июл', 'авг', 'сен', 'окт', 'ноя', 'дек'];
const monthsKk = ['қаң', 'ақп', 'нау', 'сәу', 'мам', 'мау', 'шіл', 'там', 'қыр', 'қаз', 'қар', 'жел'];
const monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String formatWhen(String lang, DateTime t) {
  final m = (lang == 'kk' ? monthsKk : lang == 'en' ? monthsEn : monthsRu)[t.month - 1];
  String p(int n) => n.toString().padLeft(2, '0');
  return '${t.day} $m, ${p(t.hour)}:${p(t.minute)}';
}
