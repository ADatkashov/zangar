import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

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

/// Marketing consent and delivery preferences, reached from the settings hub row «Рассылки и акции».
/// There is no owner reference for this screen (the 51 Client references have none): it is composed from the
/// settings-hub vocabulary of refs 34/37 (white cards on the lilac page, violet accent, centred header, large radii)
/// and recorded as a deviation in the Client matrix. Only push is offered: SMS and email consent exist in the API but
/// nothing sends them yet, so no toggle is shown for them.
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
    final c = ZHomeColors.of(context);
    return Scaffold(
      key: const Key('marketing-consent-screen'),
      backgroundColor: c.page,
      body: LayoutBuilder(builder: (context, box) {
        return ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth),
          child: Builder(builder: (context) {
            final u = context.hpx;
            final v = _ctl.value;
            return SafeArea(
              bottom: false,
              child: Column(children: [
                ZCheckoutHeader(title: s['mktTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                Expanded(
                  child: v == null
                      ? (_ctl.failed
                          ? Center(
                              child: Padding(
                                padding: EdgeInsets.all(u(60)),
                                child: Column(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(Icons.cloud_off_rounded, color: c.hint, size: u(120)),
                                  SizedBox(height: u(20)),
                                  Text(s['mktLoadFailed'], key: const Key('marketing-consent-error'), textAlign: TextAlign.center, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink)),
                                  SizedBox(height: u(24)),
                                  FilledButton(key: const Key('marketing-consent-retry'), onPressed: _ctl.load, child: Text(s['retry'])),
                                ]),
                              ),
                            )
                          : Center(key: const Key('marketing-consent-loading'), child: Semantics(label: s['rvSending'], child: const CircularProgressIndicator())))
                      : ListView(
                          padding: EdgeInsets.fromLTRB(u(37), u(8), u(37), u(48)),
                          children: [
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: u(8)),
                              child: Text(s['mktIntro'], key: const Key('marketing-consent-intro'), style: zHomeText(size: u(29), color: c.hint, height: 1.4)),
                            ),
                            SizedBox(height: u(28)),
                            _card(context, child: _pushRow(context, v)),
                            if (v.push) ...[
                              SizedBox(height: u(24)),
                              _card(context, child: _quietBlock(context, v)),
                              SizedBox(height: u(24)),
                              _card(context, child: _capBlock(context, v)),
                            ],
                          ],
                        ),
                ),
              ]),
            );
          }),
        );
      }),
    );
  }

  Widget _card(BuildContext context, {required Widget child}) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      padding: EdgeInsets.all(u(28)),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(32)), border: Border.all(color: c.cardBorder, width: 1.2)),
      child: child,
    );
  }

  Widget _pushRow(BuildContext context, MarketingConsent v) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Row(children: [
      Container(
        width: u(96),
        height: u(96),
        decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(28))),
        child: Icon(Icons.campaign_outlined, size: u(52), color: c.accent),
      ),
      SizedBox(width: u(24)),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s['mktPush'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.2)),
          SizedBox(height: u(4)),
          Text(s['mktPushSub'], style: zHomeText(size: u(26), color: c.hint, height: 1.3)),
        ]),
      ),
      Switch(key: const Key('marketing-push-switch'), value: v.push, activeTrackColor: c.accent, onChanged: _ctl.saving ? null : _ctl.setPush),
    ]);
  }

  Widget _quietBlock(BuildContext context, MarketingConsent v) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    Widget time(Key key, String label, int minute, bool start) => Expanded(
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(u(24)),
            onTap: _ctl.saving ? null : () => _pickQuiet(context, start: start),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(18)),
              decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(24))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: zHomeText(size: u(24), color: c.hint)),
                SizedBox(height: u(4)),
                Text(_hhmm(minute), style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.ink)),
              ]),
            ),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.bedtime_outlined, size: u(44), color: c.accent),
        SizedBox(width: u(16)),
        Expanded(child: Text(s['mktQuietTitle'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink))),
        if (v.hasQuietHours)
          TextButton(key: const Key('marketing-quiet-off'), onPressed: _ctl.saving ? null : () => _ctl.setQuietHours(0, 0), child: Text(s['mktQuietDisable'])),
      ]),
      SizedBox(height: u(16)),
      if (v.hasQuietHours) ...[
        Row(children: [
          time(const Key('marketing-quiet-start'), s['mktQuietFrom'], v.quietStartMinute, true),
          SizedBox(width: u(20)),
          time(const Key('marketing-quiet-end'), s['mktQuietTo'], v.quietEndMinute, false),
        ]),
        SizedBox(height: u(14)),
        Text(s['mktQuietHint'], style: zHomeText(size: u(25), color: c.hint, height: 1.35)),
      ] else
        Row(children: [
          Expanded(child: Text(s['mktQuietOff'], key: const Key('marketing-quiet-off-label'), style: zHomeText(size: u(28), color: c.hint))),
          TextButton(key: const Key('marketing-quiet-enable'), onPressed: _ctl.saving ? null : () => _ctl.setQuietHours(21 * 60, 9 * 60), child: Text(s['mktQuietEnable'])),
        ]),
    ]);
  }

  Widget _capBlock(BuildContext context, MarketingConsent v) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    Widget step(Key key, IconData icon, String label, int next, bool enabled) => Semantics(
          button: true,
          label: label,
          child: InkWell(
            key: key,
            customBorder: const CircleBorder(),
            onTap: enabled && !_ctl.saving ? () => _ctl.setMaxPerWeek(next) : null,
            child: Container(
              width: u(88),
              height: u(88),
              decoration: BoxDecoration(color: enabled ? c.tile : c.dotIdle.withValues(alpha: 0.4), shape: BoxShape.circle),
              child: Icon(icon, size: u(46), color: enabled ? c.accent : c.hint),
            ),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.event_repeat_outlined, size: u(44), color: c.accent),
        SizedBox(width: u(16)),
        Expanded(child: Text(s['mktCapTitle'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink))),
      ]),
      SizedBox(height: u(20)),
      Row(children: [
        step(const Key('marketing-cap-less'), Icons.remove_rounded, s['mktLess'], v.maxPerWeek - 1, v.maxPerWeek > 0),
        Expanded(
          child: Text(
            v.maxPerWeek == 0 ? s['mktCapNone'] : s['mktCapN'].replaceAll('{n}', '${v.maxPerWeek}'),
            key: const Key('marketing-cap-value'),
            textAlign: TextAlign.center,
            style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink),
          ),
        ),
        step(const Key('marketing-cap-more'), Icons.add_rounded, s['mktMore'], v.maxPerWeek + 1, v.maxPerWeek < 7),
      ]),
    ]);
  }
}
