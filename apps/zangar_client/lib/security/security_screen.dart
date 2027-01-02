import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:zangar_observability/zangar_observability.dart' show DiagnosticsSetting;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../account/account_api.dart' show formatPhone;
import '../account/account_widgets.dart';
import '../orders/card_date.dart' show cardDay;
import '../shell/scope.dart';
import '../ui/strings.dart';
import '../ui/text_fit.dart';
import 'security_api.dart';
import 'security_controller.dart';

/// Account security (V3.1 127:104502 / 127:104621): how you sign in and where you are signed in. Everything shown comes
/// from the server seam; when it is not provisioned the screen says so instead of inventing sessions. Passkeys come from
/// Identity itself ([PasskeyScope]). The hub shows both blocks; the other sections are pages of one block.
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
  PasskeysController? _keys;

  @override
  void initState() {
    super.initState();
    _ctl = SecurityController(widget.api)..addListener(_onCtl);
    if (widget.section != SecuritySection.passkeys) _ctl!.load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shows = widget.section != SecuritySection.devices;
    final passkeys = PasskeyScope.maybeOf(context);
    if (shows && _keys == null && passkeys != null) {
      _keys = PasskeysController(passkeys)..addListener(_onCtl);
      _keys!.load();
    }
  }

  void _onCtl() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctl?.removeListener(_onCtl);
    _ctl?.dispose();
    _keys?.dispose();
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

  Future<void> _removePasskey(Passkey passkey) async {
    final s = Strings.of(context);
    if (!await _confirm('secRemovePasskeyTitle', 'secRemovePasskeyBody') || !mounted) return;
    await _keys!.remove(passkey.id);
    if (_keys!.notice == PasskeyNotice.removeFailed && mounted) _snack(s['secActionFailed']);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final ctl = _ctl!;
    final section = widget.section;
    final title = switch (section) {
      SecuritySection.hub => s['secTitle'],
      SecuritySection.signIn => s['secSignInRow'],
      SecuritySection.passkeys => s['secTitle'],
      SecuritySection.devices => s['secDevices'],
    };
    final devices = section == SecuritySection.hub || section == SecuritySection.devices;
    final endOthers = devices && !ctl.loading && !ctl.unavailable && !ctl.failed && ctl.sessions.length > 1;
    return AccountTheme(
      builder: (context) => Scaffold(
        key: const Key('security-screen'),
        body: Column(children: [
          AccountHeader(title: title, backLabel: s['detailsBack']),
          Expanded(
            child: AccountTheme(
              builder: (context) => switch (section) {
                SecuritySection.hub => _list(context, const Key('security-hub'), [
                    _title(context, s['secSignInMethodsShort']),
                    AccountCard(children: [..._phoneRow(context), _passkeysRow(context)]),
                    const SizedBox(height: 10),
                    const DiagnosticsSetting(),
                    _appLock(context),
                    _title(context, s['secDevices']),
                    ..._devices(context),
                  ], onRefresh: ctl.load),
                SecuritySection.devices => _list(context, null, _devices(context), onRefresh: ctl.load),
                SecuritySection.signIn => _list(context, null, _signIn(context), onRefresh: ctl.load),
                SecuritySection.passkeys => _passkeys(context),
              },
            ),
          ),
          if (endOthers)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(key: const Key('security-terminate-others'), style: OutlinedButton.styleFrom(foregroundColor: ZV31.of(context).ink), onPressed: ctl.acting ? null : _terminateOthers, child: Text(s['secTerminateOthers'], textAlign: TextAlign.center)),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _list(BuildContext context, Key? key, List<Widget> children, {required Future<void> Function() onRefresh}) => RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(key: key, physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: children),
      );

  Widget _title(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 16),
        child: Semantics(header: true, child: Text(text, style: ZV31Text.section.copyWith(color: ZV31.of(context).ink))),
      );

  /// The loading, unprovisioned or failed state of the server's data; null once it is there.
  Widget? _serverState(BuildContext context) {
    final s = Strings.of(context);
    final ctl = _ctl!;
    if (ctl.loading) return Padding(padding: const EdgeInsets.all(32), child: Center(key: const Key('security-loading'), child: Semantics(label: s['rvSending'], child: const CircularProgressIndicator())));
    if (ctl.unavailable) return _Center(icon: Icons.lock_outline_rounded, title: s['secUnavailable'], titleKey: const Key('security-unavailable'));
    if (ctl.failed) return _Center(icon: Icons.cloud_off_rounded, title: s['secLoadFailed'], titleKey: const Key('security-error'), onRetry: ctl.load);
    return null;
  }

  List<Widget> _devices(BuildContext context) {
    if (_serverState(context) case final state?) return [state];
    final s = Strings.of(context);
    final ctl = _ctl!;
    final z = ZV31.of(context);
    return [
      if (ctl.sessions.isEmpty)
        Text(s['secNoSessions'], key: const Key('security-no-sessions'), style: ZV31Text.body.copyWith(color: z.inkMuted))
      else
        AccountCard(children: [
          for (final session in _ordered(ctl.sessions)) _SessionRow(key: Key('security-session-${session.id}'), session: session, acting: ctl.acting, onTerminate: () => _terminate(session)),
        ]),
    ];
  }

  /// This phone first, then the most recently active.
  List<SecuritySession> _ordered(List<SecuritySession> sessions) => [...sessions]..sort((a, b) {
        if (a.current != b.current) return a.current ? -1 : 1;
        return (b.lastAccessAt ?? b.startedAt ?? DateTime(0)).compareTo(a.lastAccessAt ?? a.startedAt ?? DateTime(0));
      });

  /// The phone sign-in, shown when the account has a verified number (a phone OTP account has no credential of its
  /// own to list) or the server lists the backing credential. Nothing changes the number, so the row opens nothing.
  List<Widget> _phoneRow(BuildContext context) {
    final phone = context.dependOnInheritedWidgetOfExactType<ShellScope>()?.profile.phone;
    if (phone == null && !_ctl!.credentials.any((c) => c.isPassword)) return const [];
    final s = Strings.of(context);
    return [_Row(icon: Icons.phone_outlined, title: s['secPhoneOtp'], subtitle: phone == null ? s['secPhoneOtpSub'] : formatPhone(phone))];
  }

  Widget _passkeysRow(BuildContext context) {
    final s = Strings.of(context);
    final keys = _keys;
    final count = keys == null || keys.loading || keys.loadFailed || keys.unavailable ? null : keys.items.length;
    return _Row(
      key: const Key('security-row-passkeys'),
      icon: Icons.lock_outline_rounded,
      title: s['secMyPasskeys'],
      subtitle: count == null ? s['secPasskeyRowSub'] : s['secPasskeyCount'].replaceAll('{n}', '$count'),
      onTap: () async {
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SecurityScreen(api: widget.api, section: SecuritySection.passkeys)));
        if (mounted) await _keys?.load();
      },
    );
  }

  /// The local biometric lock, a row with a switch. Not on the V3.1 frame.
  Widget _appLock(BuildContext context) => AppLockSetting(
        padding: const EdgeInsets.only(bottom: 10),
        layout: (context, title, subtitle, toggle) => Card(
          key: const Key('security-row-biometrics'),
          child: _Row(icon: Icons.fingerprint_rounded, title: title, subtitle: subtitle, trailing: toggle),
        ),
      );

  List<Widget> _signIn(BuildContext context) {
    if (_serverState(context) case final state?) return [state];
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final items = _keys?.items ?? const <Passkey>[];
    return [
      _title(context, s['secSignInMethods']),
      AccountCard(children: [
        ..._phoneRow(context),
        for (final p in items) _passkeyRow(context, p),
        if (items.isEmpty) Padding(padding: const EdgeInsets.all(12), child: Text(s['secNoPasskey'], style: ZV31Text.body.copyWith(color: z.inkMuted))),
      ]),
    ];
  }

  Widget _passkeyRow(BuildContext context, Passkey p) {
    final s = Strings.of(context);
    return _Row(
      icon: Icons.grid_view_outlined,
      title: p.label.isNotEmpty ? p.label : s['secPasskey'],
      subtitle: p.createdAt == null ? null : passkeyAddedOn(context, p.createdAt!),
      trailing: TextButton(
        key: Key('security-remove-passkey-${p.id}'),
        style: TextButton.styleFrom(foregroundColor: ZV31.of(context).ink, padding: const EdgeInsets.symmetric(horizontal: 4)),
        onPressed: (_keys?.acting ?? false) ? null : () => _removePasskey(p),
        child: Text(passkeyText(context, 'remove'), style: ZV31Text.label),
      ),
    );
  }

  Widget _passkeys(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final keys = _keys;
    if (keys == null || keys.unavailable) return _Center(icon: Icons.lock_outline_rounded, title: passkeyText(context, 'unavailable'), titleKey: const Key('security-unavailable'));
    if (keys.loading) return Center(key: const Key('security-loading'), child: Semantics(label: s['rvSending'], child: const CircularProgressIndicator()));
    if (keys.loadFailed) return _Center(icon: Icons.cloud_off_rounded, title: passkeyText(context, 'loadFailed'), titleKey: const Key('security-error'), onRetry: keys.load);
    final notice = keys.notice;
    return Column(children: [
      Expanded(
        child: _list(context, null, [
          _title(context, s['secMyPasskeys']),
          if (keys.items.isNotEmpty)
            AccountCard(children: [for (final p in keys.items) _passkeyRow(context, p)])
          else ...[
            const SizedBox(height: 16),
            Text(s['secNoPasskey'], textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink)),
            const SizedBox(height: 8),
            Text(s['secNoPasskeyBody'], textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
          ],
          if (notice != null && notice != PasskeyNotice.removeFailed)
            Padding(padding: const EdgeInsets.only(top: 12), child: Semantics(liveRegion: true, child: Text(passkeyText(context, notice.name), key: const Key('security-passkey-message'), textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.ink)))),
        ], onRefresh: keys.load),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: keys.supported
              ? SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(key: const Key('security-add-passkey'), style: OutlinedButton.styleFrom(foregroundColor: z.ink), onPressed: keys.acting ? null : keys.add, child: Text(passkeyText(context, 'add'), textAlign: TextAlign.center)),
                )
              : Text(passkeyText(context, 'unsupported'), key: const Key('security-passkey-unsupported'), textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
        ),
      ),
    ]);
  }
}

/// A V3.1 list row whose chevron or trailing control is optional.
class _Row extends StatelessWidget {
  const _Row({super.key, required this.icon, required this.title, this.subtitle, this.trailing, this.onTap});
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 66),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(children: [
            AccountGlyph(icon: icon, color: z.ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                if (subtitle != null) Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ]),
            ),
            if (trailing != null) trailing! else if (onTap != null) ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
          ]),
        ),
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
    final z = ZV31.of(context);
    final current = session.current;
    final detail = ZV31Text.caption.copyWith(color: z.inkMuted);
    // The server knows no device name, system or browser: only this phone knows what it is itself.
    final platform = defaultTargetPlatform == TargetPlatform.iOS ? 'iOS' : 'Android';
    final seen = session.lastAccessAt;
    final started = session.startedAt;
    final origin = [...appNames(session.clients), ?session.ipAddress].where((t) => t.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: LayoutBuilder(builder: (context, box) {
        final title = current ? s['secThisPhone'] : s['secOtherDevice'];
        final end = current
            ? null
            : TextButton(
                key: Key('security-terminate-${session.id}'),
                style: TextButton.styleFrom(foregroundColor: z.ink, padding: const EdgeInsets.symmetric(horizontal: 4)),
                onPressed: acting ? null : onTerminate,
                child: Text(s['secTerminate'], style: ZV31Text.label),
              );
        // 60: the glyph, its gap and the button's padding.
        final beside = current || wordsFit(context, [title], ZV31Text.subtitle, box.maxWidth - 60 - lineWidth(context, s['secTerminate'], ZV31Text.label));
        return Row(children: [
          AccountGlyph(icon: current ? Icons.phone_outlined : Icons.grid_view_outlined, color: z.ink),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
              if (current)
                Text('$platform · ${s['secCurrent'].toLowerCase()}', key: const Key('security-current-badge'), style: detail)
              else ...[
                if (seen != null)
                  Text(s['secLastAccess'].replaceAll('{d}', cardDay(s.lang, seen)), style: detail)
                else if (started != null)
                  Text(s['secStarted'].replaceAll('{d}', cardDay(s.lang, started)), style: detail),
                if (origin.isNotEmpty) Text(origin, style: detail),
              ],
              if (!beside) ?end,
            ]),
          ),
          if (beside) ?end,
        ]);
      }),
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
    final z = ZV31.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: z.inkMuted, size: 48),
          const SizedBox(height: 12),
          Text(title, key: titleKey, textAlign: TextAlign.center, style: ZV31Text.subtitle.copyWith(color: z.ink)),
          if (onRetry != null) ...[const SizedBox(height: 16), FilledButton(key: const Key('security-retry'), onPressed: onRetry, child: Text(s['retry']))],
        ]),
      ),
    );
  }
}
