import 'package:flutter/widgets.dart';

/// RU/KK/EN texts of the package; Russian for any other phone language.
class MapStrings {
  const MapStrings(this.lang);

  factory MapStrings.of(BuildContext context) => MapStrings(Localizations.maybeLocaleOf(context)?.languageCode ?? 'ru');

  final String lang;

  String operator [](String key) => (_t[lang] ?? _t['ru']!)[key] ?? _t['ru']![key] ?? key;

  static Map<String, Map<String, String>> get all => _t;

  static const _t = <String, Map<String, String>>{
    'ru': {
      'showOnMap': 'Открыть на карте',
      'buildRoute': 'Построить маршрут',
      'chooseApp': 'Выберите навигатор',
      'remember': 'Запомнить выбор',
      'noApps': 'Навигаторы не установлены. Откройте веб-карту или скопируйте адрес.',
      'openWeb': 'Веб-карта',
      'copyAddress': 'Скопировать адрес',
      'addressCopied': 'Адрес скопирован',
      'noPoint': 'Точка на карте не указана',
      'noPointHint': 'Для этого адреса нет координат. Скопируйте его и вставьте в навигатор.',
      'openFailed': 'Не удалось открыть карту',
      'navigator': 'Навигатор',
      'alwaysAsk': 'Всегда спрашивать',
      'routeHint': 'Маршрут строится от вашего текущего местоположения в приложении навигатора.',
    },
    'kk': {
      'showOnMap': 'Картадан ашу',
      'buildRoute': 'Бағыт құру',
      'chooseApp': 'Навигаторды таңдаңыз',
      'remember': 'Таңдауды есте сақтау',
      'noApps': 'Навигаторлар орнатылмаған. Веб-картаны ашыңыз немесе мекенжайды көшіріңіз.',
      'openWeb': 'Веб-карта',
      'copyAddress': 'Мекенжайды көшіру',
      'addressCopied': 'Мекенжай көшірілді',
      'noPoint': 'Картадағы нүкте көрсетілмеген',
      'noPointHint': 'Бұл мекенжайдың координаттары жоқ. Оны көшіріп, навигаторға қойыңыз.',
      'openFailed': 'Картаны ашу мүмкін болмады',
      'navigator': 'Навигатор',
      'alwaysAsk': 'Әрқашан сұрау',
      'routeHint': 'Бағыт навигатор қосымшасында қазіргі орныңыздан құрылады.',
    },
    'en': {
      'showOnMap': 'Open on map',
      'buildRoute': 'Build route',
      'chooseApp': 'Choose a navigator',
      'remember': 'Remember my choice',
      'noApps': 'No navigator is installed. Open a web map or copy the address.',
      'openWeb': 'Web map',
      'copyAddress': 'Copy address',
      'addressCopied': 'Address copied',
      'noPoint': 'No map point',
      'noPointHint': 'This address has no coordinates. Copy it and paste it into your navigator.',
      'openFailed': 'Could not open the map',
      'navigator': 'Navigator',
      'alwaysAsk': 'Always ask',
      'routeHint': 'The navigator builds the route from your current location.',
    },
  };
}
