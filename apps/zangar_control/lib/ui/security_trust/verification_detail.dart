import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../verification/verification_api.dart';
import '../admins/admin_parts.dart';
import 'trust_dialog.dart';
import 'trust_parts.dart';
import 'trust_strings.dart';
import 'verification_dialogs.dart';

/// One request with its documents and history; decisions are confirmed before they are sent.
class VerificationPage extends StatefulWidget {
  const VerificationPage({super.key, required this.api, required this.id, required this.canManage});
  final VerificationApi api;
  final String id;
  final bool canManage;

  @override
  State<VerificationPage> createState() => _VerificationPageState();
}

class _VerificationPageState extends State<VerificationPage> {
  int _version = 0;
  bool _busy = false;

  Future<void> _send(Verification v, String action, {String? reason, DateTime? expiresAt}) async {
    setState(() => _busy = true);
    final reload = await runTrustChange(
      context,
      () => widget.api.decide(v.id, action: action, version: v.version, reason: reason, expiresAt: expiresAt),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (reload) _version++;
    });
  }

  Future<void> _approve(Verification v) async {
    final s = TrustStrings.of(context);
    final note = v.subjectType == 'specialist' && v.type == 'IDENTITY' ? '\n${s['v.approveBadge']}' : '';
    final choice = await showApproveDialog(context, '${s['v.approveAsk']}$note');
    if (choice == null || !mounted) return;
    await _send(v, 'APPROVE', expiresAt: choice.expiresAt);
  }

  Future<void> _withReason(Verification v, String action, String title, String question) async {
    final reason = await showTrustDialog(context, title: title, body: question, confirm: title);
    if (reason == null || !mounted) return;
    await _send(v, action, reason: reason);
  }

  Widget _button(String key, String label, VoidCallback onPressed, {bool filled = false}) => filled
      ? FilledButton(key: Key(key), style: inlineButton, onPressed: _busy ? null : onPressed, child: Text(label))
      : OutlinedButton(key: Key(key), style: inlineButton, onPressed: _busy ? null : onPressed, child: Text(label));

  List<Widget> _actions(TrustStrings s, Verification v) => switch (v.status) {
    'SUBMITTED' => [_button('verification-start', s['v.start'], () => _send(v, 'START'), filled: true)],
    'IN_REVIEW' => [
      _button('verification-approve', s['v.approve'], () => _approve(v), filled: true),
      _button('verification-reject', s['v.reject'], () => _withReason(v, 'REJECT', s['v.reject'], s['v.rejectAsk'])),
    ],
    'APPROVED' => [_button('verification-revoke', s['v.revoke'], () => _withReason(v, 'REVOKE', s['v.revoke'], s['v.revokeAsk']))],
    _ => const [],
  };

  Widget _card(Key key, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.sm),
    child: ZCard(
      key: key,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );

  Widget _head(TrustStrings s, VerificationDetail d) {
    final v = d.request;
    final actions = widget.canManage ? _actions(s, v) : const <Widget>[];
    return _card(const Key('verification-head'), [
      Text('${v.subjectName} · ${s['v.${v.type}']}', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: ZSpace.sm),
      TrustBadges([
        verificationBadge(s, v.status),
        if (v.appealed) ZStatusBadge(kind: ZStatusKind.pending, label: s['v.appeal']),
        if (v.resubmission) ZStatusBadge(kind: ZStatusKind.neutral, label: s['v.resubmission']),
      ]),
      TrustLine(s['v.subjectType'], s['v.${v.subjectType}']),
      TrustLine(s['v.company'], v.partnerName),
      if (v.submittedAt != null) TrustLine(s['v.submitted'], trustWhen(s, v.submittedAt!)),
      if (v.decidedAt != null) TrustLine(s['v.decided'], trustWhen(s, v.decidedAt!)),
      if (v.expiresAt != null) TrustLine(s['v.expires'], trustWhen(s, v.expiresAt!)),
      if (v.reason != null) TrustLine(s['v.reason'], v.reason!),
      if (d.specialistVerified != null) TrustLine(s['v.badge'], d.specialistVerified! ? s['v.yes'] : s['v.no']),
      const SizedBox(height: ZSpace.sm),
      Text(s['v.manual'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
      if (actions.isNotEmpty) ...[const SizedBox(height: ZSpace.md), Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: actions)],
    ]);
  }

  List<Widget> _documents(TrustStrings s, VerificationDetail d) => [
    Text(s['v.documents'], style: Theme.of(context).textTheme.titleMedium),
    const SizedBox(height: ZSpace.sm),
    if (d.documents.isEmpty) Text(s['v.noDocuments']),
    if (d.documents.isNotEmpty && widget.canManage) Text(s['v.openNote'], style: Theme.of(context).textTheme.bodySmall),
    for (final (n, document) in d.documents.indexed)
      _card(Key('verification-document-$n'), [
        Row(
          children: [
            Expanded(child: Text('${s.fill('v.document', {'n': n + 1})} · ${(document.sizeBytes / 1024).ceil()} KB')),
            if (widget.canManage)
              TextButton(
                key: Key('verification-open-$n'),
                onPressed: () => showDocument(context, () => widget.api.documentUrl(widget.id, document.id)),
                child: Text(s['v.open']),
              ),
          ],
        ),
      ]),
  ];

  List<Widget> _history(TrustStrings s, VerificationDetail d) => [
    Text(s['history'], style: Theme.of(context).textTheme.titleMedium),
    const SizedBox(height: ZSpace.sm),
    for (final (n, entry) in d.history.indexed)
      _card(Key('verification-history-$n'), [
        Text(s[entry.action == 'SUBMITTED' ? 'v.submitted' : 'v.${entry.action}'], style: Theme.of(context).textTheme.titleSmall),
        TrustLine(s['when'], trustWhen(s, entry.at)),
        TrustLine(s['actorShort'], s['v.role.${entry.role}']),
        if (entry.reason != null) Text(entry.reason!),
      ]),
  ];

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    return TrustPageScaffold(
      title: s['v.detail'],
      child: TrustLoader<VerificationDetail>(
        version: _version,
        load: () => widget.api.request(widget.id),
        builder: (context, d, _) => ListView(
          key: const Key('verification-body'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            _head(s, d),
            ..._documents(s, d),
            const SizedBox(height: ZSpace.sm),
            ..._history(s, d),
          ],
        ),
      ),
    );
  }
}
