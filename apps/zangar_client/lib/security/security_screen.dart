import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_widgets.dart' show GradientPill, OrderSectionTitle, dateTimeText;
import '../ui/strings.dart';
import 'security_api.dart';
import 'security_controller.dart';

/// Refs 38-40: account security — sign-in methods (phone OTP, passkeys) and active devices/sessions.
/// Everything shown comes from the server seam; when it is not provisioned the screen says so honestly
/// instead of inventing sessions. Adding a passkey stays a Phase-2 browser-flow step (no SDK support yet).
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key, required this.api});
  final SecurityApi api;

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  SecurityController? _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = SecurityController(widget.api)..addListener(_onCtl);
    _ctl!.load();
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
    return Scaffold(
      key: const Key('security-screen'),
      body: LayoutBuilder(builder: (context, box) {
        return ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth),
          child: Builder(builder: (context) {
            final u = context.hpx;
            final c = ZHomeColors.of(context);
            return SafeArea(
              bottom: false,
              child: Column(children: [
                ZCheckoutHeader(title: s['secTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                Expanded(
                  child: ctl.loading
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
                                      OrderSectionTitle(s['secSignInMethods']),
                                      _signInMethods(context, ctl),
                                      OrderSectionTitle(s['secDevices']),
                                      if (ctl.sessions.length > 1)
                                        Padding(
                                          padding: EdgeInsets.fromLTRB(u(45), 0, u(45), u(20)),
                                          child: GradientPill(
                                            key: const Key('security-terminate-others'),
                                            label: s['secTerminateOthers'],
                                            compact: true,
                                            busy: ctl.acting,
                                            onPressed: ctl.acting ? null : _terminateOthers,
                                          ),
                                        ),
                                      if (ctl.sessions.isEmpty)
                                        Padding(padding: EdgeInsets.symmetric(horizontal: u(45)), child: Text(s['secNoSessions'], key: const Key('security-no-sessions'), style: zHomeText(size: u(30), color: c.hint)))
                                      else
                                        for (final session in ctl.sessions) _SessionRow(key: Key('security-session-${session.id}'), session: session, acting: ctl.acting, onTerminate: () => _terminate(session)),
                                    ],
                                  ),
                                ),
                ),
              ]),
            );
          }),
        );
      }),
    );
  }

  Widget _signInMethods(BuildContext context, SecurityController ctl) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final passkeys = [for (final cr in ctl.credentials) if (cr.isPasskey) cr];
    final hasPhone = ctl.credentials.any((cr) => cr.isPassword);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(40)),
      child: Container(
        padding: EdgeInsets.all(u(28)),
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(36)), border: Border.all(color: c.cardBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
              Icon(Icons.key_rounded, color: c.accent, size: u(52)),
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
    return Padding(
      padding: EdgeInsets.fromLTRB(u(40), 0, u(40), u(16)),
      child: Container(
        padding: EdgeInsets.all(u(24)),
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(36)), border: Border.all(color: c.cardBorder)),
        child: Row(children: [
          Icon(session.current ? Icons.smartphone_rounded : Icons.devices_rounded, color: session.current ? c.accent : c.hint, size: u(56)),
          SizedBox(width: u(20)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                session.current ? s['secCurrent'] : (session.ipAddress ?? ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink),
              ),
              if (session.clients.isNotEmpty) Text(s['secClients'].replaceAll('{c}', session.clients.join(', ')), style: zHomeText(size: u(26), color: c.hint)),
              if (session.lastAccessAt != null) Text(s['secLastAccess'].replaceAll('{d}', dateTimeText(s, session.lastAccessAt!)), style: zHomeText(size: u(26), color: c.hint)),
              if (session.startedAt != null) Text(s['secStarted'].replaceAll('{d}', dateTimeText(s, session.startedAt!)), style: zHomeText(size: u(26), color: c.hint)),
            ]),
          ),
          if (!session.current)
            TextButton(key: Key('security-terminate-${session.id}'), onPressed: acting ? null : onTerminate, child: Text(s['secTerminate'])),
        ]),
      ),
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
