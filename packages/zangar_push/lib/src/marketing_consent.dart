import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'models.dart';
import 'service.dart';

/// The signed-in person's marketing consent in one audience. Quiet hours are minutes after midnight; equal values mean
/// no quiet hours.
@immutable
class AudienceConsent {
  const AudienceConsent({required this.push, required this.quietStartMinute, required this.quietEndMinute, required this.maxPerWeek});

  final bool push;
  final int quietStartMinute;
  final int quietEndMinute;
  final int maxPerWeek;

  factory AudienceConsent.fromJson(Map<String, dynamic> j) => AudienceConsent(
        push: j['push'] == true,
        quietStartMinute: (j['quietStartMinute'] as num).toInt(),
        quietEndMinute: (j['quietEndMinute'] as num).toInt(),
        maxPerWeek: (j['maxPerWeek'] as num).toInt(),
      );
}

/// Specialists (Pro) and business users (Business) have their own consent, separate from the one the same account may have
/// given as a customer.
class MarketingConsentApi {
  const MarketingConsentApi(this.push);

  /// The app's push client: same backend and authorized sender.
  final PushApi push;

  /// Null for apps without an account audience (Client has its own screen, Control receives no marketing).
  static String? pathFor(PushApp app) => switch (app) {
        PushApp.pro => '/api/v1/pro/marketing/consent',
        PushApp.business => '/api/v1/partner/marketing/consent',
        PushApp.client || PushApp.control => null,
      };

  Future<AudienceConsent> load(PushApp app) => _send(() => http.Request('GET', _uri(app)));

  /// Only the given fields change.
  Future<AudienceConsent> update(PushApp app, {bool? consent, int? quietStartMinute, int? quietEndMinute, int? maxPerWeek}) {
    final body = jsonEncode({
      'push': ?consent,
      'quietStartMinute': ?quietStartMinute,
      'quietEndMinute': ?quietEndMinute,
      'maxPerWeek': ?maxPerWeek,
    });
    return _send(() => http.Request('PUT', _uri(app))
      ..headers['content-type'] = 'application/json'
      ..body = body);
  }

  Uri _uri(PushApp app) => Uri.parse('${push.baseUrl}${pathFor(app)!}');

  Future<AudienceConsent> _send(http.BaseRequest Function() build) async {
    final r = await push.send(build).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw PushApiException(r.statusCode);
    return AudienceConsent.fromJson(jsonDecode(r.body) as Map<String, dynamic>);
  }
}

/// The label and subtitle of the settings row that opens [AccountMarketingScreen].
String marketingConsentTitle(String languageCode) => (_strings[languageCode] ?? _strings['ru']!)['title']!;
String marketingConsentSubtitle(String languageCode) => (_strings[languageCode] ?? _strings['ru']!)['rowHint']!;

/// Opt-in to offers and news, quiet hours and the weekly limit. Theme-aware and localized like [PushSettingsScreen].
/// Off until the person switches it on; order and account notifications do not depend on it.
class AccountMarketingScreen extends StatefulWidget {
  const AccountMarketingScreen({super.key, required this.app, required this.api, required this.languageCode});

  AccountMarketingScreen.of(PushService service, {Key? key, required String languageCode})
      : this(key: key, app: service.app, api: MarketingConsentApi(service.api), languageCode: languageCode);

  final PushApp app;
  final MarketingConsentApi api;
  final String languageCode;

  /// False in builds without push: there is nothing to receive the messages with, so the row is hidden.
  static bool available() {
    final app = PushService.active?.app;
    return app != null && MarketingConsentApi.pathFor(app) != null;
  }

  @override
  State<AccountMarketingScreen> createState() => _AccountMarketingScreenState();
}

class _AccountMarketingScreenState extends State<AccountMarketingScreen> {
  AudienceConsent? _value;
  bool _failed = false;
  bool _saveFailed = false;
  bool _saving = false;

  Map<String, String> get _t => _strings[widget.languageCode] ?? _strings['ru']!;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final v = await widget.api.load(widget.app);
      if (mounted) setState(() => _value = v);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// The server's answer is what is shown: a failed save leaves the stored value on screen.
  Future<void> _save({bool? consent, int? quietStart, int? quietEnd, int? cap}) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      final v = await widget.api.update(widget.app, consent: consent, quietStartMinute: quietStart, quietEndMinute: quietEnd, maxPerWeek: cap);
      if (mounted) setState(() => _value = v);
    } on Object {
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pick(AudienceConsent v, {required bool start}) async {
    final initial = start ? v.quietStartMinute : v.quietEndMinute;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (picked == null || !mounted) return;
    final minute = picked.hour * 60 + picked.minute;
    await _save(quietStart: start ? minute : v.quietStartMinute, quietEnd: start ? v.quietEndMinute : minute);
  }

  static String _hhmm(int minute) => '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(_t['title']!)), body: SafeArea(child: _body()));

  Widget _body() {
    final t = _t;
    final v = _value;
    if (_failed) {
      return Center(
        key: const Key('marketing-consent-error'),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t['loadFailed']!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(key: const Key('marketing-consent-retry'), onPressed: _load, child: Text(t['retry']!)),
        ]),
      );
    }
    if (v == null) return const Center(key: Key('marketing-consent-loading'), child: CircularProgressIndicator());
    final quiet = v.quietStartMinute != v.quietEndMinute;
    return ListView(
      key: const Key('marketing-consent-list'),
      children: [
        if (_saveFailed)
          ListTile(
            key: const Key('marketing-consent-save-failed'),
            leading: Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error),
            title: Text(t['saveFailed']!),
          ),
        SwitchListTile(
          key: const Key('marketing-push-switch'),
          title: Text(t['offers']!),
          subtitle: Text(t['offersHint']!),
          value: v.push,
          onChanged: _saving ? null : (on) => _save(consent: on),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: Text(t['separate']!, style: Theme.of(context).textTheme.bodySmall)),
        if (v.push) ...[
          const Divider(height: 1),
          SwitchListTile(
            key: const Key('marketing-quiet-switch'),
            title: Text(t['quiet']!),
            subtitle: Text(t['quietHint']!),
            value: quiet,
            onChanged: _saving ? null : (on) => _save(quietStart: on ? 21 * 60 : 0, quietEnd: on ? 9 * 60 : 0),
          ),
          if (quiet) ...[
            ListTile(
              key: const Key('marketing-quiet-start'),
              title: Text(t['from']!),
              trailing: Text(_hhmm(v.quietStartMinute)),
              onTap: _saving ? null : () => _pick(v, start: true),
            ),
            ListTile(
              key: const Key('marketing-quiet-end'),
              title: Text(t['to']!),
              trailing: Text(_hhmm(v.quietEndMinute)),
              onTap: _saving ? null : () => _pick(v, start: false),
            ),
          ],
          const Divider(height: 1),
          ListTile(
            title: Text(t['cap']!),
            subtitle: Text('${v.maxPerWeek}', key: const Key('marketing-cap-value')),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                key: const Key('marketing-cap-less'),
                tooltip: t['less'],
                icon: const Icon(Icons.remove),
                onPressed: _saving || v.maxPerWeek <= 0 ? null : () => _save(cap: v.maxPerWeek - 1),
              ),
              IconButton(
                key: const Key('marketing-cap-more'),
                tooltip: t['more'],
                icon: const Icon(Icons.add),
                onPressed: _saving || v.maxPerWeek >= 7 ? null : () => _save(cap: v.maxPerWeek + 1),
              ),
            ]),
          ),
        ],
      ],
    );
  }
}

const _strings = <String, Map<String, String>>{
  'ru': {
    'title': 'Акции и новости',
    'rowHint': 'Отдельное согласие на рассылку',
    'offers': 'Присылать акции и новости',
    'offersHint': 'Push-уведомления с предложениями ZANGAR для вашей работы',
    'separate': 'Уведомления о заказах и аккаунте приходят независимо от этой настройки. Согласие, данное в приложении клиента, здесь не действует.',
    'quiet': 'Тихие часы',
    'quietHint': 'В это время акции не присылаются',
    'from': 'С',
    'to': 'До',
    'cap': 'Не больше сообщений в неделю',
    'less': 'Меньше',
    'more': 'Больше',
    'loadFailed': 'Не удалось загрузить настройки',
    'saveFailed': 'Не удалось сохранить, попробуйте ещё раз',
    'retry': 'Повторить',
  },
  'kk': {
    'title': 'Акциялар мен жаңалықтар',
    'rowHint': 'Таратуға бөлек келісім',
    'offers': 'Акциялар мен жаңалықтарды жіберу',
    'offersHint': 'Жұмысыңызға арналған ZANGAR ұсыныстары бар push-хабарландырулар',
    'separate': 'Тапсырыс пен аккаунт туралы хабарландырулар бұл баптауға қарамастан келеді. Клиент қолданбасында берілген келісім мұнда жарамайды.',
    'quiet': 'Тыныш сағаттар',
    'quietHint': 'Бұл уақытта акциялар жіберілмейді',
    'from': 'Бастап',
    'to': 'Дейін',
    'cap': 'Аптасына хабарлама саны, көбі',
    'less': 'Азайту',
    'more': 'Көбейту',
    'loadFailed': 'Баптауларды жүктеу мүмкін болмады',
    'saveFailed': 'Сақтау мүмкін болмады, қайталап көріңіз',
    'retry': 'Қайталау',
  },
  'en': {
    'title': 'Offers and news',
    'rowHint': 'Separate consent for offers',
    'offers': 'Send me offers and news',
    'offersHint': 'Push notifications with ZANGAR offers for your work',
    'separate': 'Order and account notifications arrive regardless of this setting. Consent given in the customer app does not apply here.',
    'quiet': 'Quiet hours',
    'quietHint': 'No offers are sent during this time',
    'from': 'From',
    'to': 'To',
    'cap': 'Most messages per week',
    'less': 'Less',
    'more': 'More',
    'loadFailed': 'Could not load settings',
    'saveFailed': 'Could not save, please try again',
    'retry': 'Retry',
  },
};
