import 'package:material_ui/material_ui.dart';

/// RU / KK / EN strings of the list screens (slots 061, 067, 102). RU is the fallback.
class TableStrings {
  const TableStrings(this.lang);
  final String lang;

  static TableStrings of(BuildContext context) => TableStrings(Localizations.localeOf(context).languageCode);

  String operator [](String key) {
    final v = _t[key];
    if (v == null) return key;
    return switch (lang) {
      'kk' => v.$2,
      'en' => v.$3,
      _ => v.$1,
    };
  }

  static const _t = <String, (String, String, String)>{
    'payoutTitle': ('Выплаты партнёрам', 'Серіктестерге төлемдер', 'Partner payouts'),
    'recipient': ('Получатель', 'Алушы', 'Recipient'),
    'refundTitle': ('Возвраты', 'Қайтарымдар', 'Refunds'),
    'shown': ('Показано', 'Көрсетілді', 'Showing'),
    'when': ('Дата и время', 'Күні мен уақыты', 'Date and time'),
    'order': ('Заказ', 'Тапсырыс', 'Order'),
    'of': ('из', '/', 'of'),
    'perPage': ('Показывать по', 'Көрсету саны', 'Per page'),
    'prev': ('Назад', 'Артқа', 'Previous'),
    'next': ('Вперёд', 'Алға', 'Next'),
    'export': ('Экспорт', 'Экспорт', 'Export'),
    'exportFailed': ('Не удалось выгрузить CSV', 'CSV жүктеу сәтсіз', 'CSV export failed'),
    'exportSaved': ('CSV скачан', 'CSV жүктелді', 'CSV downloaded'),
    'exportCopied': ('CSV скопирован в буфер обмена', 'CSV алмасу буферіне көшірілді', 'CSV copied to the clipboard'),
    'view': ('Открыть', 'Ашу', 'Open'),
    'opType': ('Тип операции', 'Операция түрі', 'Operation'),
    'opPayment': ('Оплата заказа', 'Тапсырыс төлемі', 'Order payment'),
    'parties': ('Сторона', 'Тараптар', 'Parties'),
    'client': ('Клиент', 'Клиент', 'Client'),
    'finTitle': ('Платежи и транзакции', 'Төлемдер мен транзакциялар', 'Payments and transactions'),
    'adListTitle': ('Список администраторов', 'Әкімшілер тізімі', 'Administrators list'),
    'actions': ('Действия', 'Әрекеттер', 'Actions'),
  };
}
