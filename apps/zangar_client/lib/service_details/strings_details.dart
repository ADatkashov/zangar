/// RU/KK/EN copy of the service details screen. KK is written by the team and not yet reviewed by a native speaker.
const detailsStrings = <String, Map<String, String>>{
  'ru': {
    'detailsFixedPrice': 'Фикс. цена',
    'detailsPayNote': 'Оплата после работы напрямую партнёру · комиссия 0%. Цена не изменится без вашего согласия.',
    'detailsTitle': 'Детали услуги',
    'detailsBack': 'Назад',
    'detailsShare': 'Поделиться',
    'detailsFavorite': 'Избранное',
    'detailsOrder': 'Выбрать время и заказать',
    'detailsIncluded': 'Что входит',
    'detailsNoReviews': 'Пока нет отзывов',
    'detailsPriceNegotiable': 'Договорная',
    'detailsPriceDiagnostics': 'После диагностики',
    'detailsUnavailable': 'Услуга недоступна для заказа в выбранном городе.',
    'detailsNotFound': 'Услуга не найдена или больше не доступна.',
    'detailsLoadFailed': 'Не удалось загрузить услугу',
    'detailsLoadFailedBody': 'Проверьте интернет и попробуйте ещё раз.',
    'detailsRefreshFailed': 'Не удалось обновить данные. Показаны последние загруженные.',
    'detailsOrderFailed': 'Не удалось открыть оформление заказа. Попробуйте ещё раз.',
    'detailsShareFailed': 'Не удалось открыть меню «Поделиться».',
    'detailsPhotoFailed': 'Фото недоступно',
    'detailsVerified': 'Профиль подтверждён',
    'detailsWarranty': 'Гарантия до {n} мес',
    'detailsFlexibleTime': 'В удобное время',
    'detailsTransparentPrice': 'Прозрачная цена',
    'detailsNoExperience': 'Опыт менее года',
  },
  'kk': {
    'detailsFixedPrice': 'Бекітілген баға',
    'detailsPayNote': 'Жұмыстан кейін серіктеске тікелей төлеу · комиссия 0%. Баға сіздің келісіміңізсіз өзгермейді.',
    'detailsTitle': 'Қызмет мәліметтері',
    'detailsBack': 'Артқа',
    'detailsShare': 'Бөлісу',
    'detailsFavorite': 'Таңдаулы',
    'detailsOrder': 'Уақытты таңдап, тапсырыс беру',
    'detailsIncluded': 'Не кіреді',
    'detailsNoReviews': 'Әзірге пікір жоқ',
    'detailsPriceNegotiable': 'Келісімді баға',
    'detailsPriceDiagnostics': 'Диагностикадан кейін',
    'detailsUnavailable': 'Қызметке таңдалған қалада тапсырыс беру мүмкін емес.',
    'detailsNotFound': 'Қызмет табылмады немесе енді қолжетімсіз.',
    'detailsLoadFailed': 'Қызметті жүктеу мүмкін болмады',
    'detailsLoadFailedBody': 'Интернетті тексеріп, қайталап көріңіз.',
    'detailsRefreshFailed': 'Деректерді жаңарту мүмкін болмады. Соңғы жүктелгені көрсетілді.',
    'detailsOrderFailed': 'Тапсырысты ресімдеуді ашу мүмкін болмады. Қайталап көріңіз.',
    'detailsShareFailed': '«Бөлісу» мәзірін ашу мүмкін болмады.',
    'detailsPhotoFailed': 'Фото қолжетімсіз',
    'detailsVerified': 'Профиль расталған',
    'detailsWarranty': '{n} айға дейін кепілдік',
    'detailsFlexibleTime': 'Ыңғайлы уақытта',
    'detailsTransparentPrice': 'Ашық баға',
    'detailsNoExperience': 'Тәжірибесі бір жылға жетпейді',
  },
  'en': {
    'detailsFixedPrice': 'Fixed price',
    'detailsPayNote': 'Pay the partner directly after the work · 0% commission. The price will not change without your consent.',
    'detailsTitle': 'Service details',
    'detailsBack': 'Back',
    'detailsShare': 'Share',
    'detailsFavorite': 'Favourite',
    'detailsOrder': 'Choose a time and order',
    'detailsIncluded': 'What is included',
    'detailsNoReviews': 'No reviews yet',
    'detailsPriceNegotiable': 'Negotiable',
    'detailsPriceDiagnostics': 'After diagnostics',
    'detailsUnavailable': 'This service cannot be ordered in the selected city.',
    'detailsNotFound': 'The service was not found or is no longer available.',
    'detailsLoadFailed': 'Could not load the service',
    'detailsLoadFailedBody': 'Check your connection and try again.',
    'detailsRefreshFailed': 'Could not refresh. Showing the last loaded data.',
    'detailsOrderFailed': 'Could not open the order flow. Please try again.',
    'detailsShareFailed': 'Could not open the share menu.',
    'detailsPhotoFailed': 'Photo unavailable',
    'detailsVerified': 'Verified profile',
    'detailsWarranty': 'Up to {n} months warranty',
    'detailsFlexibleTime': 'At a convenient time',
    'detailsTransparentPrice': 'Transparent price',
    'detailsNoExperience': 'Less than a year of experience',
  },
};

String _group(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return b.toString();
}

/// The bare grouped count ("328", "1 500"): used where the reference shows no noun after the number.
String groupedNumber(int n) => _group(n);

/// "328 отзывов" / "1 review" / "328 пікір": the count is localised with the right plural form.
String reviewCountLabel(String lang, int n) {
  final c = _group(n);
  switch (lang) {
    case 'en':
      return '$c ${n == 1 ? 'review' : 'reviews'}';
    case 'kk':
      return '$c пікір';
    default:
      final m100 = n % 100, m10 = n % 10;
      final word = (m100 >= 11 && m100 <= 14) ? 'отзывов' : m10 == 1 ? 'отзыв' : (m10 >= 2 && m10 <= 4) ? 'отзыва' : 'отзывов';
      return '$c $word'.replaceFirst('$c ', '$c ').replaceAll(' ', ' ');
  }
}

/// One decimal; comma in Russian and Kazakh, point in English.
String ratingLabel(String lang, double rating) {
  final v = rating.toStringAsFixed(1);
  return lang == 'en' ? v : v.replaceFirst('.', ',');
}

/// "5 лет опыта" / "1 year of experience" / "5 жыл тәжірибе"; null experience shows nothing.
String? experienceLabel(String lang, int? years, String noExperience) {
  if (years == null) return null;
  if (years == 0) return noExperience;
  switch (lang) {
    case 'en':
      return '$years ${years == 1 ? 'year' : 'years'} of experience';
    case 'kk':
      return '$years жыл тәжірибе';
    default:
      final m100 = years % 100, m10 = years % 10;
      final word = (m100 >= 11 && m100 <= 14) ? 'лет' : m10 == 1 ? 'год' : (m10 >= 2 && m10 <= 4) ? 'года' : 'лет';
      return '$years $word опыта';
  }
}
