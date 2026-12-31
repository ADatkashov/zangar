import 'package:flutter/widgets.dart';

import 'models.dart';

/// The languages the apps ship.
const appLanguages = {'ru', 'kk', 'en'};

/// The language the app shows: the user's choice, otherwise the phone's language, otherwise Russian (the same rule as the
/// apps' locale resolution).
String appLanguage(String? chosen) {
  final code = chosen ?? WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  return appLanguages.contains(code) ? code : 'ru';
}

/// Android channel names by id, as the phone's notification settings show them. The ids are a contract with the backend and
/// never change; creating a channel again with the same id only renames it.
Map<String, String> pushChannelNames(String language) => _names[language] ?? _names['ru']!;

const _names = {
  'ru': {pushChannelId: 'ZANGAR', pushChannelOrders: 'Заказы', pushChannelReminders: 'Напоминания', pushChannelSupport: 'Поддержка', pushChannelMarketing: 'Акции и новости'},
  'kk': {pushChannelId: 'ZANGAR', pushChannelOrders: 'Тапсырыстар', pushChannelReminders: 'Еске салулар', pushChannelSupport: 'Қолдау', pushChannelMarketing: 'Акциялар мен жаңалықтар'},
  'en': {pushChannelId: 'ZANGAR', pushChannelOrders: 'Orders', pushChannelReminders: 'Reminders', pushChannelSupport: 'Support', pushChannelMarketing: 'Offers and news'},
};
