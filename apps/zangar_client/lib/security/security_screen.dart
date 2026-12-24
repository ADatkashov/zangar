import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_widgets.dart' show GradientPill, OrderSectionTitle, dateTimeText;
import '../ui/strings.dart';
import 'security_api.dart';
import 'security_controller.dart';

/// Refs 38-40: account security — sign-in methods (phone OTP, passkeys) and active devices/sessions.
/// Everything shown comes from the server seam; when it is not provisioned the screen says so honestly
/// instead of inventing sessions. Adding a passkey stays a Phase-2 browser-flow step (no SDK support yet).
/// Which part of account security a [SecurityScreen] shows: the hub of ref 38 or one of its pages (39 passkeys, 40 devices).
enum SecuritySection { hub, signIn, passkeys, devices }

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key, required this.api, this.section = SecuritySection.hub});
  final SecurityApi api;
  final SecuritySection section;

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  SecurityController? _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = SecurityController(widget.api)..addListener(_onCtl);
    if (widget.section != SecuritySection.hub) _ctl!.load();
  }

  void _onCtl() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctl?.removeListener(_onCtl);
    _ctl?.dispose();
    super.dispose();
  }

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<bool> _confirm(String titleKey, String bodyKey) async {
    final s = Strings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s[titleKey]),
        content: Text(s[bodyKey]),
        actions: [
          TextButton(key: const Key('security-cancel'), onPressed: () => Navigator.of(context).pop(false), child: Text(s['cancel'])),
          FilledButton(key: const Key('security-confirm'), onPressed: () => Navigator.of(context).pop(true), child: Text(s['logoutConfirm'])),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _terminate(SecuritySession session) async {
    final s = Strings.of(context);
    if (!await _confirm('secTerminateTitle', 'secTerminateBody') || !mounted) return;
    if (!await _ctl!.terminateSession(session.id) && mounted) _snack(s['secActionFailed']);
  }

  Future<void> _terminateOthers() async {
    final s = Strings.of(context);
    if (!await _confirm('secTerminateOthersTitle', 'secTerminateOthersBody') || !mounted) return;
    if (!await _ctl!.terminateOthers() && mounted) _snack(s['secActionFailed']);
  }

  Future<void> _removePasskey(SecurityCredential credential) async {
    final s = Strings.of(context);
    if (!await _confirm('secRemovePasskeyTitle', 'secRemovePasskeyBody') || !mounted) return;
    if (!await _ctl!.removeCredential(credential.id) && mounted) _snack(s['secActionFailed']);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final ctl = _ctl!;
    final section = widget.section;
    final title = switch (section) {
      SecuritySection.hub => s['secTitle'],
      SecuritySection.signIn => s['secSignInRow'],
      SecuritySection.passkeys => s['secPasskey'],
      SecuritySection.devices => s['secDevices'],
    };
    return Scaffold(
      key: const Key('security-screen'),
      backgroundColor: ZHomeColors.of(context).page,
      body: LayoutBuilder(builder: (context, box) {
        return ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth),
          child: Builder(builder: (context) {
            final u = context.hpx;
            final c = ZHomeColors.of(context);
            return SafeArea(
              bottom: false,
              child: Column(children: [
                ZCheckoutHeader(title: title, backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                Expanded(
                  child: section == SecuritySection.hub
                      ? _hub(context)
                      : ctl.loading
                      ? Center(key: const Key('security-loading'), child: Semantics(label: s['rvSending'], child: const CircularProgressIndicator()))
                      : ctl.unavailable
                          ? _Center(icon: Icons.lock_outline_rounded, title: s['secUnavailable'], titleKey: const Key('security-unavailable'))
                          : ctl.failed
                              ? _Center(icon: Icons.cloud_off_rounded, title: s['secLoadFailed'], titleKey: const Key('security-error'), onRetry: ctl.load)
                              : RefreshIndicator(
                                  onRefresh: ctl.load,
                                  child: ListView(
                                    physics: const AlwaysScrollableScrollPhysics(),
                                    padding: EdgeInsets.only(bottom: u(40)),
                                    children: [
                                      if (section != SecuritySection.signIn) _Lead(icon: section == SecuritySection.passkeys ? Icons.fingerprint_rounded : Icons.devices_outlined, text: section == SecuritySection.passkeys ? s['secPasskeyLead'] : s['secDevicesLead']),
                                      if (section == SecuritySection.signIn) ...[OrderSectionTitle(s['secSignInMethods']), _signInMethods(context, ctl)],
                                      if (section == SecuritySection.passkeys) ...[_signInMethods(context, ctl, passkeysOnly: true), Padding(padding: EdgeInsets.fromLTRB(u(40), u(24), u(40), 0), child: _Note(s['secPasskeyNote'], key: const Key('security-passkey-note')))],
                                      if (section == SecuritySection.devices) ...[
                                      if (ctl.sessions.isEmpty)
                                        Padding(padding: EdgeInsets.symmetric(horizontal: u(45)), child: Text(s['secNoSessions'], key: const Key('security-no-sessions'), style: zHomeText(size: u(30), color: c.hint)))
                                      else
                                        for (final session in ctl.sessions) _SessionRow(key: Key('security-session-${session.id}'), session: session, acting: ctl.acting, onTerminate: () => _terminate(session)),
                                        Padding(padding: EdgeInsets.fromLTRB(u(40), u(8), u(40), 0), child: _Note(s['secDevicesNote'], key: const Key('security-devices-note'))),
                                      ],
                                    ],
                                  ),
                                ),
                ),
                if (section == SecuritySection.devices && !ctl.loading && !ctl.unavailable && !ctl.failed && ctl.sessions.length > 1)
                  Padding(
                    padding: EdgeInsets.fromLTRB(u(40), u(16), u(40), u(40)),
                    child: GradientPill(
                      key: const Key('security-terminate-others'),
                      label: s['secTerminateOthers'],
                      busy: ctl.acting,
                      onPressed: ctl.acting ? null : _terminateOthers,
                    ),
                  ),
              ]),
            );
          }),
        );
      }),
    );
  }

  /// Ref 38 hub: shield medallion, lead line, one row per area and the recommendation note. The «change phone number» row of the
  /// mock is absent: no Identity endpoint changes the number (recorded in the matrix, never a dead control).
  Widget _hub(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    void open(SecuritySection section) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SecurityScreen(api: widget.api, section: section)));
    Widget row(String key, IconData icon, String title, String sub, SecuritySection target) => Padding(
          padding: EdgeInsets.only(bottom: u(16)),
          child: Material(
            color: c.card,
            borderRadius: BorderRadius.circular(u(24)),
            child: InkWell(
              key: Key(key),
              borderRadius: BorderRadius.circular(u(24)),
              onTap: () => open(target),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: u(28), vertical: u(26)),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(u(24)), border: Border.all(color: c.cardBorder, width: 1.2)),
                child: Row(children: [
                  Icon(icon, color: c.accent, size: u(60)),
                  SizedBox(width: u(24)),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
                      SizedBox(height: u(4)),
                      Text(sub, style: zHomeText(size: u(26), color: c.hint, height: 1.25)),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.ink, size: u(48)),
                ]),
              ),
            ),
          ),
        );
    return ListView(
      key: const Key('security-hub'),
      padding: EdgeInsets.fromLTRB(u(37), u(8), u(37), u(40)),
      children: [
        Center(child: Container(width: u(180), height: u(180), decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(48))), child: Icon(Icons.verified_user_outlined, size: u(100), color: c.accent))),
        SizedBox(height: u(24)),
        Text(s['secHubLead'], textAlign: TextAlign.center, style: zHomeText(size: u(32), color: c.ink, height: 1.3)),
        SizedBox(height: u(36)),
        row('security-row-signin', Icons.vpn_key_outlined, s['secSignInRow'], s['secSignInRowSub'], SecuritySection.signIn),
        row('security-row-passkeys', Icons.fingerprint_rounded, s['secPasskey'], s['secPasskeyRowSub'], SecuritySection.passkeys),
        row('security-row-devices', Icons.devices_outlined, s['secDevices'], s['secDevicesRowSub'], SecuritySection.devices),
        SizedBox(height: u(8)),
        _Note(s['secHubNote']),
      ],
    );
  }

  Widget _signInMethods(BuildContext context, SecurityController ctl, {bool passkeysOnly = false}) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final passkeys = [for (final cr in ctl.credentials) if (cr.isPasskey) cr];
    final hasPhone = !passkeysOnly && ctl.credentials.any((cr) => cr.isPassword);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(40)),
      child: Container(
        padding: EdgeInsets.all(u(28)),
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(36)), border: Border.all(color: c.cardBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (passkeysOnly && passkeys.isNotEmpty) ...[
            Row(children: [
              Expanded(child: Text(s['secMyPasskeys'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink))),
              Text('${passkeys.length}', key: const Key('security-passkey-count'), style: zHomeText(size: u(28), color: c.hint)),
            ]),
            SizedBox(height: u(20)),
          ],
          if (hasPhone)
            Row(children: [
              Icon(Icons.phone_android_rounded, color: c.accent, size: u(52)),
              SizedBox(width: u(20)),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['secPhoneOtp'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
                  Text(s['secPhoneOtpSub'], style: zHomeText(size: u(26), color: c.hint, height: 1.25)),
                ]),
              ),
            ]),
          if (hasPhone && passkeys.isNotEmpty) SizedBox(height: u(20)),
          for (final p in passkeys) ...[
            Row(children: [
              Container(width: u(76), height: u(76), decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(22))), child: Icon(Icons.key_rounded, color: c.accent, size: u(44))),
              SizedBox(width: u(20)),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.label?.isNotEmpty == true ? p.label! : s['secPasskey'], maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
                  if (p.createdAt != null) Text(dateTimeText(s, p.createdAt!), style: zHomeText(size: u(26), color: c.hint)),
                ]),
              ),
              IconButton(
                key: Key('security-remove-passkey-${p.id}'),
                tooltip: s['secPasskey'],
                onPressed: ctl.acting ? null : () => _removePasskey(p),
                icon: Icon(Icons.delete_outline_rounded, color: c.hint, size: u(48)),
              ),
            ]),
            SizedBox(height: u(16)),
          ],
          if (passkeys.isEmpty)
            Row(children: [
              Icon(Icons.key_off_rounded, color: c.hint, size: u(52)),
              SizedBox(width: u(20)),
              Expanded(child: Text(s['secNoPasskey'], style: zHomeText(size: u(30), color: c.hint))),
            ]),
        ]),
      ),
    );
  }
}

class _Lead extends StatelessWidget {
  const _Lead({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(u(60), u(8), u(60), u(32)),
      child: Column(children: [
        Container(width: u(160), height: u(160), decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(44))), child: Icon(icon, size: u(90), color: c.accent)),
        SizedBox(height: u(20)),
        Text(text, textAlign: TextAlign.center, style: zHomeText(size: u(30), color: c.ink, height: 1.3)),
      ]),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({super.key, required this.session, required this.acting, required this.onTerminate});
  final SecuritySession session;
  final bool acting;
  final VoidCallback onTerminate;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final current = session.current;
    final detail = zHomeText(size: u(25), color: c.hint, height: 1.3);
    return Padding(
      padding: EdgeInsets.fromLTRB(u(40), 0, u(40), u(14)),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: u(22), vertical: u(20)),
        decoration: BoxDecoration(
          color: current ? c.tile : c.card,
          borderRadius: BorderRadius.circular(u(22)),
          border: Border.all(color: current ? c.accent : c.cardBorder.withValues(alpha: 0.55), width: current ? 1.4 : 1),
        ),
        child: Row(children: [
          Container(
            width: u(76),
            height: u(76),
            decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(22))),
            child: Icon(current ? Icons.smartphone_rounded : Icons.devices_rounded, color: current ? c.accent : c.hint, size: u(44)),
          ),
          SizedBox(width: u(20)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(session.ipAddress ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink))),
                if (current) ...[
                  SizedBox(width: u(12)),
                  Container(
                    key: const Key('security-current-badge'),
                    padding: EdgeInsets.symmetric(horizontal: u(14), vertical: u(4)),
                    decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(40)), border: Border.all(color: c.accent.withValues(alpha: 0.5))),
                    child: Text(s['secCurrent'], style: zHomeText(size: u(24), weight: FontWeight.w700, color: c.accent)),
                  ),
                ],
              ]),
              if (appNames(session.clients).isNotEmpty) Text(s['secClients'].replaceAll('{c}', appNames(session.clients).join(', ')), style: detail),
              if (session.lastAccessAt != null) Text(s['secLastAccess'].replaceAll('{d}', dateTimeText(s, session.lastAccessAt!)), style: detail),
              if (session.startedAt != null) Text(s['secStarted'].replaceAll('{d}', dateTimeText(s, session.startedAt!)), style: detail),
            ]),
          ),
          if (!current)
            TextButton(key: Key('security-terminate-${session.id}'), onPressed: acting ? null : onTerminate, child: Text(s['secTerminate'])),
        ]),
      ),
    );
  }
}

/// Info note of refs 38-40: circled "i" plus a short recommendation on a tinted rounded block.
class _Note extends StatelessWidget {
  const _Note(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      padding: EdgeInsets.all(u(26)),
      decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(28))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline_rounded, size: u(44), color: c.accent),
        SizedBox(width: u(18)),
        Expanded(child: Text(text, style: zHomeText(size: u(27), color: c.ink, height: 1.3))),
      ]),
    );
  }
}

class _Center extends StatelessWidget {
  const _Center({required this.icon, required this.title, required this.titleKey, this.onRetry});
  final IconData icon;
  final String title;
  final Key titleKey;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(u(60)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: c.hint, size: u(120)),
          SizedBox(height: u(20)),
          Text(title, key: titleKey, textAlign: TextAlign.center, style: zHomeText(size: u(36), weight: FontWeight.w800, color: c.ink, height: 1.25)),
          if (onRetry != null) ...[SizedBox(height: u(24)), GradientPill(key: const Key('security-retry'), label: s['retry'], compact: true, onPressed: onRetry)],
        ]),
      ),
    );
  }
}
