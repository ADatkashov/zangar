import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_security_api.dart';
import '../disputes/models.dart';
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
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final sessions = _sessions;
    final credentials = _credentials;
    return ZCard(
      key: const Key('set-security-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['secTitle'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          if (_failed)
            Row(
              children: [
                Expanded(
                  child: Text(
                    s['dirFailed'],
                    key: const Key('sec-error'),
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  ),
                ),
                TextButton(
                  key: const Key('sec-retry'),
                  onPressed: _load,
                  child: Text(s['retry']),
                ),
              ],
            )
          else if (sessions == null)
            const ZSkeleton(key: Key('sec-loading'), height: 64)
          else ...[
            if (sessions.isEmpty)
              Text(s['secEmpty'], style: t.bodyMedium?.copyWith(color: z.muted))
            else
              for (final sn in sessions)
                Padding(
                  key: Key('sec-session-${sn.id}'),
                  padding: const EdgeInsets.only(bottom: ZSpace.xs),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sn.ipAddress.isEmpty ? sn.id : sn.ipAddress,
                              style: t.bodyMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              [
                                if (sn.startedAt != null)
                                  '${s['secStarted']}: ${formatWhen(s.lang, sn.startedAt!)}',
                                if (sn.lastAccessAt != null)
                                  '${s['secLastAccess']}: ${formatWhen(s.lang, sn.lastAccessAt!)}',
                                if (sn.clients.isNotEmpty)
                                  sn.clients.join(', '),
                              ].join(' · '),
                              style: t.bodySmall?.copyWith(color: z.muted),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      if (sn.current)
                        Flexible(
                          child: ZStatusBadge(
                            kind: ZStatusKind.confirmed,
                            label: s['secCurrent'],
                          ),
                        )
                      else
                        TextButton(
                          key: Key('sec-revoke-${sn.id}'),
                          onPressed: _busy
                              ? null
                              : () =>
                                    _confirmAct('secRevokeAsk', () => widget.api.revokeSession(sn.id)),
                          child: Text(s['secRevoke']),
                        ),
                    ],
                  ),
                ),
            if (sessions.length > 1)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const Key('sec-revoke-all'),
                  onPressed: _busy
                      ? null
                      : () => _confirmAct('secRevokeAllAsk', widget.api.revokeOtherSessions),
                  child: Text(s['secRevokeAll']),
                ),
              ),
            const Divider(height: 18),
            if (credentials != null && credentials.isNotEmpty)
              for (final c in credentials)
                Padding(
                  key: Key('sec-cred-${c.id}'),
                  padding: const EdgeInsets.only(bottom: ZSpace.xs),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          [
                            c.type,
                            if (c.label.isNotEmpty) c.label,
                            if (c.createdAt != null)
                              formatWhen(s.lang, c.createdAt!),
                          ].join(' · '),
                          style: t.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (c.type != 'password')
                        IconButton(
                          key: Key('sec-cred-del-${c.id}'),
                          tooltip: s['secRevoke'],
                          onPressed: _busy
                              ? null
                              : () => _confirmAct('secCredentialAsk', () => widget.api.deleteCredential(c.id)),
                          icon: const Icon(Icons.delete_outline, size: 19),
                        ),
                    ],
                  ),
                )
            else if (credentials != null)
              Text(
                s['secNoCredentials'],
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
          ],
        ],
      ),
    );
  }
}
