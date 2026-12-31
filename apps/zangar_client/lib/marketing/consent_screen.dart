import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../booking/http_backend.dart' show HttpBackend;
import '../checkout/scope.dart';
import '../ui/strings.dart';
import 'consent_api.dart';
import 'consent_controller.dart';
import 'http_consent_api.dart';

/// The consent API of the running app: the real HTTP backend when signed in, an honest "not connected" otherwise.
ConsentApi consentApiOf(BuildContext context) {
  final api = CheckoutScope.of(context).api;
  return api is HttpBackend ? HttpConsentApi.of(api) : api is ConsentApi ? api as ConsentApi : const NotConnectedConsentApi();
}

/// Marketing consent and delivery preferences (V3.1 127:104417), reached from «Рассылки и акции». Only push is offered:
/// SMS and email consent exist in the API but nothing sends them yet, so no toggle is shown for them.
class MarketingConsentScreen extends StatefulWidget {
  const MarketingConsentScreen({super.key, required this.api});
  final ConsentApi api;

  @override
  State<MarketingConsentScreen> createState() => _MarketingConsentScreenState();
}

class _MarketingConsentScreenState extends State<MarketingConsentScreen> {
  late final ConsentController _ctl;
  bool _notified = false;

  @override
  void initState() {
    super.initState();
    _ctl = ConsentController(widget.api);
    _ctl.load(); // its synchronous part notifies nobody yet; the listener is added after it
    _ctl.addListener(_onCtl);
  }

  void _onCtl() {
    if (!mounted) return;
    if (_ctl.saveFailed && !_notified) {
      _notified = true;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['mktSaveFailed'])));
      _ctl.ackSaveFailure();
    }
    if (!_ctl.saveFailed) _notified = false;
    setState(() {});
  }

  @override
  void dispose() {
    _ctl.removeListener(_onCtl);
    _ctl.dispose();
    super.dispose();
  }

  static String _hhmm(int minute) => '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

  Future<void> _pickQuiet(BuildContext context, {required bool start}) async {
    final v = _ctl.value;
    if (v == null) return;
    final initial = start ? v.quietStartMinute : v.quietEndMinute;
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
      builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!), // 24h in every language
    );
    if (picked == null) return;
    final minute = picked.hour * 60 + picked.minute;
    await _ctl.setQuietHours(start ? minute : v.quietStartMinute, start ? v.quietEndMinute : minute);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final v = _ctl.value;
    return AccountPage(
      key: const Key('marketing-consent-screen'),
      title: s['mktTitle'],
      backLabel: s['detailsBack'],
      children: [
        AccountTheme(builder: (context) {
          final z = ZV31.of(context);
          if (v == null) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: _ctl.failed
                  ? Column(children: [
                      Text(s['mktLoadFailed'], key: const Key('marketing-consent-error'), textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.ink)),
                      const SizedBox(height: 16),
                      FilledButton(key: const Key('marketing-consent-retry'), onPressed: _ctl.load, child: Text(s['retry'])),
                    ])
                  : Center(key: const Key('marketing-consent-loading'), child: Semantics(label: s['rvSending'], child: const CircularProgressIndicator())),
            );
          }
          return Material(
            type: MaterialType.transparency,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(s['mktIntro'], key: const Key('marketing-consent-intro'), style: ZV31Text.body.copyWith(color: z.inkMuted)),
              const SizedBox(height: 8),
              _toggle(context, title: s['mktPush'], subtitle: s['mktPushSub'], control: Switch(key: const Key('marketing-push-switch'), value: v.push, onChanged: _ctl.saving ? null : _ctl.setPush)),
              if (v.push) ...[
                ..._quiet(context, v),
                _cap(context, v),
                // Acts at once, so no chevron.
                if (v.maxPerWeek > 0)
                  InkWell(
                    key: const Key('marketing-stop'),
                    onTap: _ctl.saving ? null : () => _ctl.setPush(false),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Row(children: [
                        AccountGlyph(icon: Icons.close_rounded, color: z.ink),
                        const SizedBox(width: 12),
                        Expanded(child: Text(s['mktCapNone'], style: ZV31Text.subtitle.copyWith(color: z.ink))),
                      ]),
                    ),
                  ),
              ],
            ]),
          );
        }),
      ],
    );
  }

  Widget _toggle(BuildContext context, {required String title, required String subtitle, required Widget control, Key? subtitleKey}) {
    final z = ZV31.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
              const SizedBox(height: 2),
              Text(subtitle, key: subtitleKey, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ]),
          ),
          const SizedBox(width: 12),
          control,
        ]),
      ),
    );
  }

  /// The quiet hours switch and, while they are on, the two times (a tap picks another).
  List<Widget> _quiet(BuildContext context, MarketingConsent v) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final on = v.hasQuietHours;
    Widget time(Key key, String label, int minute, bool start) => OutlinedButton(
          key: key,
          onPressed: _ctl.saving ? null : () => _pickQuiet(context, start: start),
          child: Wrap(children: [Text('$label '), Text(_hhmm(minute))]),
        );
    return [
      _toggle(
        context,
        title: s['mktQuietTitle'],
        subtitle: on ? s['mktQuietHint'] : s['mktQuietOff'],
        subtitleKey: on ? null : const Key('marketing-quiet-off-label'),
        control: Switch(
          key: Key(on ? 'marketing-quiet-off' : 'marketing-quiet-enable'),
          value: on,
          onChanged: _ctl.saving ? null : (value) => value ? _ctl.setQuietHours(21 * 60, 9 * 60) : _ctl.setQuietHours(0, 0),
        ),
      ),
      if (on)
        Padding(
          padding: EdgeInsets.only(bottom: z.radiusTag),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            time(const Key('marketing-quiet-start'), s['mktQuietFrom'], v.quietStartMinute, true),
            time(const Key('marketing-quiet-end'), s['mktQuietTo'], v.quietEndMinute, false),
          ]),
        ),
    ];
  }

  Widget _cap(BuildContext context, MarketingConsent v) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    Widget step(Key key, IconData icon, String label, int next, bool enabled) => IconButton(key: key, tooltip: label, icon: Icon(icon), color: z.ink, onPressed: enabled && !_ctl.saving ? () => _ctl.setMaxPerWeek(next) : null);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(children: [
        AccountGlyph(icon: Icons.calendar_today_outlined, color: z.ink),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s['mktCapTitle'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
            Text(v.maxPerWeek == 0 ? s['mktCapNone'] : s['mktCapN'].replaceAll('{n}', '${v.maxPerWeek}'), key: const Key('marketing-cap-value'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ]),
        ),
        step(const Key('marketing-cap-less'), Icons.remove_rounded, s['mktLess'], v.maxPerWeek - 1, v.maxPerWeek > 0),
        step(const Key('marketing-cap-more'), Icons.add_rounded, s['mktMore'], v.maxPerWeek + 1, v.maxPerWeek < 7),
      ]),
    );
  }
}
