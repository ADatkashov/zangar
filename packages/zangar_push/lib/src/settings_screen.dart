import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'service.dart';

/// Notification settings shared by the four apps. Theme-aware (it uses the host app's [ThemeData], so light and dark come for free)
/// and localized RU/KK/EN by [languageCode]. Settings live on the backend (per account and app), so they survive sign-out and a new phone.
class PushSettingsScreen extends StatefulWidget {
  const PushSettingsScreen({super.key, required this.service, required this.languageCode, this.footer = const []});

  final PushService service;

  /// The host app's own rows under the notification switches.
  final List<Widget> footer;

  /// `ru`, `kk` or `en`; anything else renders Russian.
  final String languageCode;

  /// Opens the screen for the running app's push service; false when this build has no push (the caller then hides its row).
  static bool available() => PushService.active != null;

  @override
  State<PushSettingsScreen> createState() => _PushSettingsScreenState();
}

class _PushSettingsScreenState extends State<PushSettingsScreen> {
  PushPreferences? _prefs;
  bool _requesting = false;

  Future<void> _enable() async {
    if (_requesting) return;
    setState(() => _requesting = true);
    try {
      await widget.service.enableOnDevice();
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }

  bool _failed = false;
  bool _saveFailed = false;

  Map<String, String> get _t => _strings[_strings.containsKey(widget.languageCode) ? widget.languageCode : 'ru']!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final p = await widget.service.loadPreferences();
      if (mounted) setState(() => _prefs = p);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Optimistic: the switch moves at once and returns to the server's truth when the save fails.
  Future<void> _set(PushPreferences next, {bool? push, bool? hide, bool? orders, bool? reminders, bool? support}) async {
    final before = _prefs;
    setState(() {
      _prefs = next;
      _saveFailed = false;
    });
    try {
      final saved = await widget.service.updatePreferences(push: push, hideDetails: hide, orders: orders, reminders: reminders, support: support);
      if (mounted) setState(() => _prefs = saved);
    } on Object {
      if (mounted) {
        setState(() {
          _prefs = before;
          _saveFailed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<PushStatus>(
        valueListenable: widget.service.statusChanges,
        builder: (context, status, child) => _body(context, status),
      );

  Widget _body(BuildContext context, PushStatus status) {
    final t = _t;
    final p = _prefs;
    final scheme = Theme.of(context).colorScheme;
    final denied = status == PushStatus.permissionDenied;
    Widget body;
    if (_failed) {
      body = Center(
        key: const Key('push-settings-failed'),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t['loadFailed']!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: _load, child: Text(t['retry']!)),
        ]),
      );
    } else if (p == null) {
      body = const Center(key: Key('push-settings-loading'), child: CircularProgressIndicator());
    } else {
      body = ListView(
        key: const Key('push-settings-list'),
        children: [
          if (denied && p.push)
            ListTile(
              key: const Key('push-settings-denied'),
              leading: Icon(Icons.notifications_off_outlined, color: scheme.error),
              title: Text(t['denied']!),
              subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t['deniedHint']!),
                TextButton(
                  key: const Key('push-device-enable'),
                  onPressed: _requesting ? null : _enable,
                  child: Text(t['enableDevice']!),
                ),
              ]),
            ),
          if (_saveFailed)
            ListTile(
              key: const Key('push-settings-save-failed'),
              leading: Icon(Icons.error_outline, color: scheme.error),
              title: Text(t['saveFailed']!),
            ),
          SwitchListTile(
            key: const Key('push-switch-push'),
            title: Text(t['push']!),
            subtitle: Text(t['pushHint']!),
            value: p.push,
            onChanged: (v) => _set(p.copyWith(push: v), push: v),
          ),
          const Divider(height: 1),
          _section(t['categories']!),
          SwitchListTile(
            key: const Key('push-switch-orders'),
            title: Text(t['orders']!),
            subtitle: Text(t['ordersHint']!),
            value: p.orders,
            onChanged: p.push ? (v) => _set(p.copyWith(orders: v), orders: v) : null,
          ),
          SwitchListTile(
            key: const Key('push-switch-reminders'),
            title: Text(t['reminders']!),
            subtitle: Text(t['remindersHint']!),
            value: p.reminders,
            onChanged: p.push ? (v) => _set(p.copyWith(reminders: v), reminders: v) : null,
          ),
          SwitchListTile(
            key: const Key('push-switch-support'),
            title: Text(t['support']!),
            subtitle: Text(t['supportHint']!),
            value: p.support,
            onChanged: p.push ? (v) => _set(p.copyWith(support: v), support: v) : null,
          ),
          const Divider(height: 1),
          _section(t['privacy']!),
          SwitchListTile(
            key: const Key('push-switch-hide'),
            title: Text(t['hide']!),
            subtitle: Text(t['hideHint']!),
            value: p.hideDetails,
            onChanged: p.push ? (v) => _set(p.copyWith(hideDetails: v), hide: v) : null,
          ),
          ...widget.footer,
        ],
      );
    }
    return Scaffold(appBar: AppBar(title: Text(t['title']!)), body: SafeArea(child: body));
  }

  Widget _section(String label) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(label, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}

/// The settings row label the host apps show next to their other rows.
String pushSettingsTitle(String languageCode) => (_strings[languageCode] ?? _strings['ru']!)['row']!;

const _strings = <String, Map<String, String>>{
  'ru': {
    'title': 'Уведомления',
    'row': 'Настройки уведомлений',
    'push': 'Push-уведомления',
    'pushHint': 'Получать уведомления на это устройство',
    'categories': 'Что присылать',
    'orders': 'Заказы',
    'ordersHint': 'Статусы заказов и действия, которые от вас ждут',
    'reminders': 'Напоминания',
    'remindersHint': 'Скорые визиты, сроки подтверждения и назначения',
    'support': 'Поддержка и споры',
    'supportHint': 'Сообщения поддержки и обращения по заказам',
    'privacy': 'Конфиденциальность',
    'hide': 'Скрывать подробности',
    'hideHint': 'Без названия услуги, номера заказа и времени визита',
    'denied': 'На этом устройстве уведомления выключены',
    'enableDevice': 'Разрешить уведомления',
    'deniedHint': 'Разрешите их в системных настройках приложения',
    'loadFailed': 'Не удалось загрузить настройки',
    'saveFailed': 'Не удалось сохранить, попробуйте ещё раз',
    'retry': 'Повторить',
  },
  'kk': {
    'title': 'Хабарландырулар',
    'row': 'Хабарландыру баптаулары',
    'push': 'Push-хабарландырулар',
    'pushHint': 'Осы құрылғыға хабарландыру алу',
    'categories': 'Не жіберілсін',
    'orders': 'Тапсырыстар',
    'ordersHint': 'Тапсырыс күйлері және сізден күтілетін әрекеттер',
    'reminders': 'Еске салулар',
    'remindersHint': 'Жақын визиттер, растау мерзімдері және тағайындаулар',
    'support': 'Қолдау және даулар',
    'supportHint': 'Қолдау хабарламалары және тапсырыс бойынша өтініштер',
    'privacy': 'Құпиялылық',
    'hide': 'Мәліметтерді жасыру',
    'hideHint': 'Қызмет атауынсыз, тапсырыс нөмірінсіз және визит уақытынсыз',
    'denied': 'Бұл құрылғыда хабарландырулар өшірулі',
    'enableDevice': 'Хабарландыруларға рұқсат беру',
    'deniedHint': 'Қолданбаның жүйелік баптауларында рұқсат беріңіз',
    'loadFailed': 'Баптауларды жүктеу мүмкін болмады',
    'saveFailed': 'Сақтау мүмкін болмады, қайталап көріңіз',
    'retry': 'Қайталау',
  },
  'en': {
    'title': 'Notifications',
    'row': 'Notification settings',
    'push': 'Push notifications',
    'pushHint': 'Receive notifications on this device',
    'categories': 'What to send',
    'orders': 'Orders',
    'ordersHint': 'Order statuses and actions waiting for you',
    'reminders': 'Reminders',
    'remindersHint': 'Upcoming visits, confirmation deadlines and assignments',
    'support': 'Support and disputes',
    'supportHint': 'Support messages and order disputes',
    'privacy': 'Privacy',
    'hide': 'Hide details',
    'hideHint': 'No service name, order number or visit time',
    'denied': 'Notifications are off on this device',
    'enableDevice': 'Allow notifications',
    'deniedHint': 'Allow them in the app system settings',
    'loadFailed': 'Could not load settings',
    'saveFailed': 'Could not save, please try again',
    'retry': 'Retry',
  },
};
