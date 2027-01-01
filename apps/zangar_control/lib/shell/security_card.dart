import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_security_api.dart';
import '../disputes/models.dart';
import '../ui/localization/settings_v31_loc.dart';
import '../ui/settings/v31_parts.dart';
import '../ui/strings.dart';

/// The operator's own sessions and credentials (existing /me/security endpoints;
/// the subject always comes from the token). Password-type credentials are
/// protected server-side and get no delete action here.
class SecurityCard extends StatefulWidget {
  const SecurityCard({super.key, required this.api});
  final AccountSecurityApi api;

  @override
  State<SecurityCard> createState() => _SecurityCardState();
}

class _SecurityCardState extends State<SecurityCard> {
  List<AccountSession>? _sessions;
  List<AccountCredential>? _credentials;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final sessions = await widget.api.sessions();
      List<AccountCredential> credentials = const [];
      try {
        credentials = await widget.api.credentials();
      } catch (_) {
        credentials = const [];
      }
      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        _credentials = credentials;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  /// Ending a session or removing a sign-in method cannot be undone, so it takes a second tap.
  Future<void> _confirmAct(String question, Future<void> Function() run) async {
    final s = Strings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(s[question]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s['cancel'])),
          FilledButton(
            key: const Key('sec-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(s['secRevoke']),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _act(run);
  }

  Future<void> _act(Future<void> Function() run) async {
    setState(() => _busy = true);
    try {
      await run();
    } on ControlApiException catch (e) {
      // Removing a sign-in method needs a fresh sign-in: say so instead of silently doing nothing.
      _say(e.code == 'reauth_required' ? 'secReauth' : 'dirActionFailed');
    } catch (_) {
      _say('dirActionFailed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) _load();
  }

  void _say(String key) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)[key])));
  }

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  Widget _view(BuildContext context) {
    final s = Strings.of(context);
    final own = SettingsV31Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    final sessions = _sessions;
    final credentials = _credentials;
    final quiet = TextButton.styleFrom(foregroundColor: z.ink, textStyle: ZV31Text.label);
    String date(DateTime d) => v31Day(s.lang, d.toLocal());
    return Column(
      key: const Key('set-security-card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V31Card(
          title: own['activeSessions'],
          children: [
            if (_failed)
              Row(
                children: [
                  Expanded(child: Text(s['dirFailed'], key: const Key('sec-error'), style: muted)),
                  TextButton(key: const Key('sec-retry'), onPressed: _load, child: Text(s['retry'])),
                ],
              )
            else if (sessions == null)
              ZV31Skeleton(key: const Key('sec-loading'), label: own['activeSessions'], hero: false)
            else ...[
              if (sessions.isEmpty) Text(s['secEmpty'], style: muted),
              for (final sn in sessions)
                V31ListRow(
                  key: Key('sec-session-${sn.id}'),
                  leading: V31IconTile(sn.current ? Icons.verified_user_outlined : Icons.devices_outlined),
                  title: sn.current ? own['thisSession'] : own['session'],
                  subtitle: [
                    if (sn.clients.isNotEmpty) sn.clients.join(', '),
                    if (sn.ipAddress.isNotEmpty) sn.ipAddress,
                    if (sn.lastAccessAt ?? sn.startedAt case final DateTime seen) formatWhen(s.lang, seen.toLocal()),
                  ].join(' · '),
                  trailing: sn.current
                      ? ZV31StatusTag(s['secCurrent'], tone: ZV31Tone.success)
                      : TextButton(
                          key: Key('sec-revoke-${sn.id}'),
                          style: quiet,
                          onPressed: _busy
                              ? null
                              : () => _confirmAct('secRevokeAsk', () => widget.api.revokeSession(sn.id)),
                          child: Text(s['secRevoke']),
                        ),
                ),
              if (sessions.length > 1)
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    key: const Key('sec-revoke-all'),
                    style: v31DangerStyle(context),
                    onPressed: _busy ? null : () => _confirmAct('secRevokeAllAsk', widget.api.revokeOtherSessions),
                    child: Text(own['endOthers'], textAlign: TextAlign.center),
                  ),
                ),
            ],
          ],
        ),
        if (!_failed && sessions != null && credentials != null) ...[
          const SizedBox(height: 12),
          V31Card(
            title: own['signInMethods'],
            children: [
              if (credentials.isEmpty) Text(s['secNoCredentials'], style: muted),
              for (final c in credentials)
                V31ListRow(
                  key: Key('sec-cred-${c.id}'),
                  title: switch (c.type) {
                    'password' => own['password'],
                    'otp' || 'totp' => own['otp'],
                    _ => c.type,
                  },
                  subtitle: c.type == 'password'
                      ? own['passwordNote']
                      : [
                          if (c.label.isNotEmpty) c.label,
                          if (c.createdAt != null) own['addedOn'].replaceAll('{date}', date(c.createdAt!)),
                        ].join(' · '),
                  trailing: c.type == 'password'
                      ? null
                      : TextButton(
                          key: Key('sec-cred-del-${c.id}'),
                          style: quiet,
                          onPressed: _busy
                              ? null
                              : () => _confirmAct('secCredentialAsk', () => widget.api.deleteCredential(c.id)),
                          child: Text(own['remove']),
                        ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
