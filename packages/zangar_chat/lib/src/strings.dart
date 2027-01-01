import 'package:flutter/widgets.dart';

import 'api/chat_api.dart';
import 'models/message.dart';
import 'models/page.dart';

/// Texts of the chat in the three app languages.
class ChatStrings {
  const ChatStrings(this.lang);

  final String lang;

  static ChatStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return ChatStrings(tables.containsKey(code) ? code : 'ru');
  }

  String operator [](String key) => tables[lang]?[key] ?? tables['ru']![key] ?? key;

  String write(ChatSide side) => this[side == ChatSide.client ? 'writeMaster' : 'writeClient'];
  String peer(ChatSide side) => this[side == ChatSide.client ? 'master' : 'client'];
  String closed(ChatClosedReason reason) => this['closed_${reason.wire}'];
  String status(OutgoingStatus status) => this['status_${status.name}'];
  List<String> quickReplies(ChatSide side) => [for (var i = 1; i <= 3; i++) this['quick_${side.name}_$i']];
  String orderNumber(String number) => this['orderNumber'].replaceAll('{n}', number);

  /// The shorter texts of the soft look's frames.
  String orderLine(String number) => this['orderLine'].replaceAll('{n}', number);
  String closedShort(ChatClosedReason reason) => this['short_closed_${reason.wire}'];
  String unread(int n) => this['unread'].replaceAll('{n}', '$n');

  static const tables = <String, Map<String, String>>{
    'ru': {
      'writeMaster': 'Написать мастеру',
      'writeClient': 'Написать клиенту',
      'history': 'История переписки',
      'master': 'Мастер',
      'client': 'Клиент',
      'orderNumber': 'Заказ № {n}',
      'back': 'Назад',
      'today': 'Сегодня',
      'yesterday': 'Вчера',
      'hint': 'Сообщение…',
      'send': 'Отправить',
      'status_sending': 'Отправляется',
      'status_sent': 'Отправлено',
      'status_delivered': 'Доставлено',
      'status_read': 'Прочитано',
      'status_failed': 'Не отправлено',
      'retry': 'Повторить',
      'offline': 'Нет соединения. Показана сохранённая переписка.',
      'loadFailed': 'Не удалось загрузить переписку',
      'olderFailed': 'Не удалось загрузить старые сообщения',
      'empty': 'Сообщений пока нет',
      'emptyHint': 'Напишите, чтобы уточнить детали визита.',
      'revoked': 'Переписка недоступна',
      'revokedHint': 'Доступ к этому чату закрыт.',
      'closed_completed': 'Заказ завершён. Переписка доступна только для чтения',
      'closed_cancelled': 'Заказ отменён. Переписка доступна только для чтения',
      'closed_declined': 'Заказ отклонён. Переписка доступна только для чтения',
      'closed_no_specialist': 'Мастер не назначен. Переписка доступна только для чтения',
      'rateLimited': 'Слишком много сообщений. Подождите минуту и повторите.',
      'full': 'В этом чате достигнут предел сообщений.',
      'unread': 'Непрочитанных сообщений: {n}',
      'newMessages': 'К новым сообщениям',
      'quick_client_1': 'Жду вас',
      'quick_client_2': 'Подъезд 2',
      'quick_client_3': 'Позвоните в домофон',
      'quick_specialist_1': 'Уже выезжаю',
      'quick_specialist_2': 'Скоро буду',
      'quick_specialist_3': 'Я на месте',
      'chat': 'Чат',
      'orderLine': 'Заказ №{n}',
      'tapRetry': 'Не отправлено. Нажмите, чтобы повторить.',
      'short_closed_completed': 'Заказ завершён. Только для чтения',
      'short_closed_cancelled': 'Заказ отменён. Только для чтения',
      'short_closed_declined': 'Заказ отклонён. Только для чтения',
      'short_closed_no_specialist': 'Мастер не назначен. Только для чтения',
    },
    'kk': {
      'writeMaster': 'Шеберге жазу',
      'writeClient': 'Клиентке жазу',
      'history': 'Хат алмасу тарихы',
      'master': 'Шебер',
      'client': 'Клиент',
      'orderNumber': 'Тапсырыс № {n}',
      'back': 'Артқа',
      'today': 'Бүгін',
      'yesterday': 'Кеше',
      'hint': 'Хабарлама…',
      'send': 'Жіберу',
      'status_sending': 'Жіберілуде',
      'status_sent': 'Жіберілді',
      'status_delivered': 'Жеткізілді',
      'status_read': 'Оқылды',
      'status_failed': 'Жіберілмеді',
      'retry': 'Қайталау',
      'offline': 'Байланыс жоқ. Сақталған хат алмасу көрсетіліп тұр.',
      'loadFailed': 'Хат алмасуды жүктеу мүмкін болмады',
      'olderFailed': 'Ескі хабарламаларды жүктеу мүмкін болмады',
      'empty': 'Әзірге хабарлама жоқ',
      'emptyHint': 'Келу мәліметтерін нақтылау үшін жазыңыз.',
      'revoked': 'Хат алмасу қолжетімсіз',
      'revokedHint': 'Бұл чатқа кіру жабылды.',
      'closed_completed': 'Тапсырыс аяқталды. Хат алмасуды тек оқуға болады',
      'closed_cancelled': 'Тапсырыс тоқтатылды. Хат алмасуды тек оқуға болады',
      'closed_declined': 'Тапсырыс қабылданбады. Хат алмасуды тек оқуға болады',
      'closed_no_specialist': 'Шебер тағайындалмаған. Хат алмасуды тек оқуға болады',
      'rateLimited': 'Хабарлама тым көп. Бір минут күтіп, қайталаңыз.',
      'full': 'Бұл чатта хабарлама шегіне жетті.',
      'unread': 'Оқылмаған хабарламалар: {n}',
      'newMessages': 'Жаңа хабарламаларға',
      'quick_client_1': 'Сізді күтіп отырмын',
      'quick_client_2': '2-кіреберіс',
      'quick_client_3': 'Домофонға қоңырау шалыңыз',
      'quick_specialist_1': 'Жолға шықтым',
      'quick_specialist_2': 'Жақында боламын',
      'quick_specialist_3': 'Мен келдім',
      'chat': 'Чат',
      'orderLine': 'Тапсырыс №{n}',
      'tapRetry': 'Жіберілмеді. Қайталау үшін басыңыз.',
      'short_closed_completed': 'Тапсырыс аяқталды. Тек оқуға болады',
      'short_closed_cancelled': 'Тапсырыс тоқтатылды. Тек оқуға болады',
      'short_closed_declined': 'Тапсырыс қабылданбады. Тек оқуға болады',
      'short_closed_no_specialist': 'Шебер тағайындалмаған. Тек оқуға болады',
    },
    'en': {
      'writeMaster': 'Message the specialist',
      'writeClient': 'Message the client',
      'history': 'Message history',
      'master': 'Specialist',
      'client': 'Client',
      'orderNumber': 'Order № {n}',
      'back': 'Back',
      'today': 'Today',
      'yesterday': 'Yesterday',
      'hint': 'Message…',
      'send': 'Send',
      'status_sending': 'Sending',
      'status_sent': 'Sent',
      'status_delivered': 'Delivered',
      'status_read': 'Read',
      'status_failed': 'Not sent',
      'retry': 'Retry',
      'offline': 'No connection. Showing saved messages.',
      'loadFailed': 'Could not load the messages',
      'olderFailed': 'Could not load older messages',
      'empty': 'No messages yet',
      'emptyHint': 'Write to agree on the details of the visit.',
      'revoked': 'This chat is not available',
      'revokedHint': 'Your access to this chat has ended.',
      'closed_completed': 'The order is completed. The chat is read only',
      'closed_cancelled': 'The order is cancelled. The chat is read only',
      'closed_declined': 'The order is declined. The chat is read only',
      'closed_no_specialist': 'No specialist is assigned. The chat is read only',
      'rateLimited': 'Too many messages. Wait a minute and try again.',
      'full': 'This chat has reached its message limit.',
      'unread': 'Unread messages: {n}',
      'newMessages': 'Jump to new messages',
      'quick_client_1': 'I am waiting for you',
      'quick_client_2': 'Entrance 2',
      'quick_client_3': 'Ring the intercom',
      'quick_specialist_1': 'I am on my way',
      'quick_specialist_2': 'I will be there soon',
      'quick_specialist_3': 'I have arrived',
      'chat': 'Chat',
      'orderLine': 'Order №{n}',
      'tapRetry': 'Not sent. Tap to retry.',
      'short_closed_completed': 'The order is completed. Read only',
      'short_closed_cancelled': 'The order is cancelled. Read only',
      'short_closed_declined': 'The order is declined. Read only',
      'short_closed_no_specialist': 'No specialist is assigned. Read only',
    },
  };
}
