import 'package:flutter/widgets.dart';

import 'strings_booking.dart';

/// Minimal localization for the auth slice (RU default, KK, EN). Wake-up texts come from the SDK's ColdStartMessages.
class Strings {
  Strings(this.lang);

  final String lang;

  static Strings of(BuildContext context) => Strings(Localizations.localeOf(context).languageCode);

  static const _t = <String, Map<String, String>>{
    'ru': {
      'signIn': 'Войти',
      'tagline': 'Услуги для дома рядом с вами',
      'connecting': 'Подключение…',
      'inBrowser': 'Завершите вход в браузере: введите номер телефона и код из SMS. Затем вы вернётесь в приложение.',
      'completing': 'Завершаем вход…',
      'cancel': 'Отменить',
      'cancelledTitle': 'Вход отменён',
      'cancelledBody': 'Вы закрыли браузер до завершения входа. SMS повторно не отправляется, пока вы сами не нажмёте «Войти».',
      'failedTitle': 'Не удалось войти',
      'failedBody': 'Проверьте интернет и попробуйте ещё раз.',
      'retry': 'Повторить',
      'back': 'Назад',
      'expiredTitle': 'Сессия истекла',
      'expiredBody': 'Войдите снова.',
      'signedInTitle': 'Вы вошли',
      'signedInBody': 'Сессия сохранена на этом телефоне и восстановится после перезапуска.',
      'refresh': 'Обновить сессию',
      'refreshing': 'Обновляем…',
      'refreshedAt': 'Сессия обновлена в',
      'refreshFailed': 'Не удалось обновить сейчас. Сессия сохранена, попробуйте позже.',
      'logout': 'Выйти',
      'env': 'Окружение',
    },
    'kk': {
      'signIn': 'Кіру',
      'tagline': 'Үйге арналған қызметтер жаныңызда',
      'connecting': 'Қосылу…',
      'inBrowser': 'Кіруді браузерде аяқтаңыз: телефон нөмірін және SMS кодын енгізіңіз. Содан кейін қолданбаға ораласыз.',
      'completing': 'Кіру аяқталуда…',
      'cancel': 'Бас тарту',
      'cancelledTitle': 'Кіру тоқтатылды',
      'cancelledBody': 'Кіру аяқталмай браузерді жаптыңыз. «Кіру» батырмасын өзіңіз баспайынша SMS қайта жіберілмейді.',
      'failedTitle': 'Кіру мүмкін болмады',
      'failedBody': 'Интернетті тексеріп, қайталап көріңіз.',
      'retry': 'Қайталау',
      'back': 'Артқа',
      'expiredTitle': 'Сеанс аяқталды',
      'expiredBody': 'Қайта кіріңіз.',
      'signedInTitle': 'Сіз кірдіңіз',
      'signedInBody': 'Сеанс осы телефонда сақталды, қолданбаны қайта іске қосқанда қалпына келеді.',
      'refresh': 'Сеансты жаңарту',
      'refreshing': 'Жаңартылуда…',
      'refreshedAt': 'Сеанс жаңартылды:',
      'refreshFailed': 'Қазір жаңарту мүмкін болмады. Сеанс сақталған, кейінірек көріңіз.',
      'logout': 'Шығу',
      'env': 'Орта',
    },
    'en': {
      'signIn': 'Sign in',
      'tagline': 'Home services near you',
      'connecting': 'Connecting…',
      'inBrowser': 'Finish signing in in the browser: enter your phone number and the SMS code. You will then return to the app.',
      'completing': 'Finishing sign-in…',
      'cancel': 'Cancel',
      'cancelledTitle': 'Sign-in cancelled',
      'cancelledBody': 'You closed the browser before finishing. No SMS is sent again unless you tap "Sign in" yourself.',
      'failedTitle': 'Could not sign in',
      'failedBody': 'Check your connection and try again.',
      'retry': 'Try again',
      'back': 'Back',
      'expiredTitle': 'Session expired',
      'expiredBody': 'Please sign in again.',
      'signedInTitle': 'You are signed in',
      'signedInBody': 'The session is stored on this phone and is restored after a restart.',
      'refresh': 'Refresh session',
      'refreshing': 'Refreshing…',
      'refreshedAt': 'Session refreshed at',
      'refreshFailed': 'Could not refresh now. The session is kept, try again later.',
      'logout': 'Sign out',
      'env': 'Environment',
    },
  };

  String operator [](String key) {
    final l = _t.containsKey(lang) ? lang : 'ru';
    return _t[l]![key] ?? bookingStrings[l]![key] ?? bookingStrings['en']![key] ?? _t['en']![key]!;
  }

  /// Locale code for the SDK's wake-up texts (unknown languages fall back to Russian here, not to the SDK's English).
  String get sdkLocale => _t.containsKey(lang) ? lang : 'ru';
}
