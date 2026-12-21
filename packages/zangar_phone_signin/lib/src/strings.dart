import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';

/// RU / KK / EN texts of the two sign-in screens. Russian is the fallback (the product's first language).
class PhoneSignInStrings {
  PhoneSignInStrings(this.lang);
  final String lang;

  static PhoneSignInStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return PhoneSignInStrings(_t.containsKey(code) ? code : 'ru');
  }

  String operator [](String key) => _t[lang]?[key] ?? _t['ru']![key] ?? key;

  /// A text with `{name}` placeholders filled in.
  String format(String key, Map<String, String> values) {
    var text = this[key];
    values.forEach((k, v) => text = text.replaceAll('{$k}', v));
    return text;
  }

  /// What a person should read for a server answer. Never contains a number, a code or a token.
  String errorFor(NativeSignInError e) => this[switch (e) {
    NativeSignInError.invalidPhone => 'errInvalidPhone',
    NativeSignInError.invalidCode => 'errInvalidCode',
    NativeSignInError.expired => 'errExpired',
    NativeSignInError.tooManyAttempts => 'errTooMany',
    NativeSignInError.rateLimited => 'errRateLimited',
    NativeSignInError.deliveryFailed => 'errDelivery',
    NativeSignInError.useBrowser || NativeSignInError.unavailable || NativeSignInError.network => 'errNetwork',
  }];

  static const _t = <String, Map<String, String>>{
    'ru': {
      'verify': 'Подтвердить',
      'noCode': 'Не получили код?',
      'continue': 'Продолжить',
      'phoneLabel': 'Номер телефона',
      'phoneHint': '+7 701 123 45 67',
      'getCode': 'Получить код',
      'codeLabel': 'Код из SMS',
      'codeSentTo': 'Код отправлен на {phone}',
      'confirm': 'Войти',
      'resendIn': 'Отправить код снова через {s} с',
      'resend': 'Отправить код снова',
      'newCode': 'Запросить новый код',
      'editPhone': 'Изменить номер',
      'sending': 'Отправляем код…',
      'verifying': 'Проверяем код…',
      'failedTitle': 'Не удалось войти',
      'retry': 'Повторить',
      'errInvalidPhone': 'Введите номер телефона полностью, например +7 701 123 45 67.',
      'errInvalidCode': 'Неверный код. Проверьте и повторите.',
      'errExpired': 'Код устарел. Запросите новый.',
      'errTooMany': 'Слишком много попыток. Запросите новый код.',
      'errRateLimited': 'Слишком много запросов. Попробуйте позже.',
      'errDelivery': 'Не удалось отправить SMS. Повторите позже.',
      'errNetwork': 'Нет связи с сервером. Проверьте интернет и повторите.',
    },
    'kk': {
      'verify': 'Растау',
      'noCode': 'Код келмеді ме?',
      'continue': 'Жалғастыру',
      'phoneLabel': 'Телефон нөмірі',
      'phoneHint': '+7 701 123 45 67',
      'getCode': 'Код алу',
      'codeLabel': 'SMS-тегі код',
      'codeSentTo': 'Код {phone} нөміріне жіберілді',
      'confirm': 'Кіру',
      'resendIn': 'Кодты {s} с кейін қайта жіберу',
      'resend': 'Кодты қайта жіберу',
      'newCode': 'Жаңа код сұрау',
      'editPhone': 'Нөмірді өзгерту',
      'sending': 'Код жіберілуде…',
      'verifying': 'Код тексерілуде…',
      'failedTitle': 'Кіру мүмкін болмады',
      'retry': 'Қайталау',
      'errInvalidPhone': 'Телефон нөмірін толық енгізіңіз, мысалы +7 701 123 45 67.',
      'errInvalidCode': 'Код қате. Тексеріп, қайталаңыз.',
      'errExpired': 'Кодтың мерзімі өтті. Жаңасын сұраңыз.',
      'errTooMany': 'Талпыныс тым көп. Жаңа код сұраңыз.',
      'errRateLimited': 'Сұрау тым көп. Кейінірек қайталаңыз.',
      'errDelivery': 'SMS жіберілмеді. Кейінірек қайталаңыз.',
      'errNetwork': 'Сервермен байланыс жоқ. Интернетті тексеріп, қайталаңыз.',
    },
    'en': {
      'verify': 'Confirm',
      'noCode': 'Didn\'t get the code?',
      'continue': 'Continue',
      'phoneLabel': 'Phone number',
      'phoneHint': '+7 701 123 45 67',
      'getCode': 'Get code',
      'codeLabel': 'SMS code',
      'codeSentTo': 'Code sent to {phone}',
      'confirm': 'Sign in',
      'resendIn': 'Send the code again in {s} s',
      'resend': 'Send the code again',
      'newCode': 'Request a new code',
      'editPhone': 'Change number',
      'sending': 'Sending the code…',
      'verifying': 'Checking the code…',
      'failedTitle': 'Could not sign in',
      'retry': 'Try again',
      'errInvalidPhone': 'Enter the full phone number, for example +7 701 123 45 67.',
      'errInvalidCode': 'Wrong code. Check it and try again.',
      'errExpired': 'The code has expired. Request a new one.',
      'errTooMany': 'Too many attempts. Request a new code.',
      'errRateLimited': 'Too many requests. Try again later.',
      'errDelivery': 'Could not send the SMS. Try again later.',
      'errNetwork': 'No connection to the server. Check the internet and try again.',
    },
  };
}
