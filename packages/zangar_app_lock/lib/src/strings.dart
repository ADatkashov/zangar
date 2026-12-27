import 'package:flutter/widgets.dart';

import 'app_lock.dart';
import 'biometrics.dart';

const _texts = <String, Map<String, String>>{
  'ru': {
    'setting': 'Биометрический вход',
    'settingSub': 'Вход по отпечатку пальца / Face ID',
    'noBiometrics': 'Добавьте отпечаток пальца или Face ID в настройках телефона.',
    'offerTitle': 'Входить по отпечатку или Face ID?',
    'offerBody': 'При запуске приложение попросит подтвердить, что это вы. Отпечаток и лицо остаются в телефоне: приложение их не получает.',
    'offerLater': 'Это можно включить позже: Профиль → Безопасность.',
    'enable': 'Включить',
    'skip': 'Не сейчас',
    'lockedTitle': 'Приложение заблокировано',
    'lockedBody': 'Подтвердите отпечатком пальца или Face ID.',
    'unlock': 'Разблокировать',
    'otherWay': 'Войти другим способом',
    'otherWayNote': 'Вы выйдете из аккаунта на этом устройстве и войдёте заново.',
    'signInAgain': 'Войти заново',
    'failed': 'Не распознано. Попробуйте ещё раз.',
    'cancelled': 'Подтверждение отменено.',
    'lockedOut': 'Слишком много попыток. Повторите позже или войдите другим способом.',
    'unavailable': 'Биометрия сейчас недоступна. Повторите или войдите другим способом.',
    'changed': 'Биометрия на телефоне изменилась. Ради безопасности войдите в аккаунт заново.',
    'reasonUnlock': 'Подтвердите, что это вы, чтобы открыть приложение',
    'reasonEnable': 'Подтвердите, чтобы включить биометрический вход',
    'reasonDisable': 'Подтвердите, чтобы отключить биометрический вход',
    'promptTitle': 'Подтверждение личности',
    'promptCancel': 'Отмена',
  },
  'kk': {
    'setting': 'Биометриялық кіру',
    'settingSub': 'Саусақ ізі / Face ID арқылы кіру',
    'noBiometrics': 'Телефон параметрлерінде саусақ ізін немесе Face ID қосыңыз.',
    'offerTitle': 'Саусақ ізі немесе Face ID арқылы кіресіз бе?',
    'offerBody': 'Қосымша ашылғанда сіз екеніңізді растауды сұрайды. Саусақ ізі мен бет бейнесі телефонда қалады: қосымша оларды алмайды.',
    'offerLater': 'Мұны кейін қосуға болады: Профиль → Қауіпсіздік.',
    'enable': 'Қосу',
    'skip': 'Қазір емес',
    'lockedTitle': 'Қосымша құлыпталған',
    'lockedBody': 'Саусақ ізімен немесе Face ID арқылы растаңыз.',
    'unlock': 'Құлыпты ашу',
    'otherWay': 'Басқа тәсілмен кіру',
    'otherWayNote': 'Осы құрылғыда аккаунттан шығып, қайта кіресіз.',
    'signInAgain': 'Қайта кіру',
    'failed': 'Танылмады. Қайталап көріңіз.',
    'cancelled': 'Растау тоқтатылды.',
    'lockedOut': 'Әрекет тым көп. Кейінірек қайталаңыз немесе басқа тәсілмен кіріңіз.',
    'unavailable': 'Биометрия қазір қолжетімсіз. Қайталаңыз немесе басқа тәсілмен кіріңіз.',
    'changed': 'Телефондағы биометрия өзгерді. Қауіпсіздік үшін аккаунтқа қайта кіріңіз.',
    'reasonUnlock': 'Қосымшаны ашу үшін өзіңіз екеніңізді растаңыз',
    'reasonEnable': 'Биометриялық кіруді қосу үшін растаңыз',
    'reasonDisable': 'Биометриялық кіруді өшіру үшін растаңыз',
    'promptTitle': 'Жеке басты растау',
    'promptCancel': 'Бас тарту',
  },
  'en': {
    'setting': 'Biometric sign-in',
    'settingSub': 'Fingerprint / Face ID',
    'noBiometrics': 'Add a fingerprint or Face ID in the phone settings.',
    'offerTitle': 'Use your fingerprint or Face ID?',
    'offerBody': 'The app will ask you to confirm it is you when it opens. Your fingerprint and face stay on the phone: the app never gets them.',
    'offerLater': 'You can turn this on later: Profile → Security.',
    'enable': 'Turn on',
    'skip': 'Not now',
    'lockedTitle': 'The app is locked',
    'lockedBody': 'Confirm with your fingerprint or Face ID.',
    'unlock': 'Unlock',
    'otherWay': 'Sign in another way',
    'otherWayNote': 'You will be signed out on this device and sign in again.',
    'signInAgain': 'Sign in again',
    'failed': 'Not recognised. Try again.',
    'cancelled': 'Confirmation cancelled.',
    'lockedOut': 'Too many attempts. Try again later or sign in another way.',
    'unavailable': 'Biometrics are unavailable right now. Try again or sign in another way.',
    'changed': 'The biometrics on this phone have changed. For your security, sign in again.',
    'reasonUnlock': 'Confirm it is you to open the app',
    'reasonEnable': 'Confirm to turn on biometric sign-in',
    'reasonDisable': 'Confirm to turn off biometric sign-in',
    'promptTitle': 'Confirm your identity',
    'promptCancel': 'Cancel',
  },
};

/// A text of this package in the app's language (Russian when the language is not one of ours).
String appLockText(BuildContext context, String key) {
  final code = Localizations.maybeLocaleOf(context)?.languageCode;
  return (_texts[code] ?? _texts['ru']!)[key]!;
}

String appLockProblemText(BuildContext context, LockProblem problem) => appLockText(context, problem.name);

/// The system prompt's words for [reasonKey].
BiometricPromptText appLockPrompt(BuildContext context, String reasonKey) => BiometricPromptText(
      reason: appLockText(context, reasonKey),
      title: appLockText(context, 'promptTitle'),
      cancel: appLockText(context, 'promptCancel'),
    );
