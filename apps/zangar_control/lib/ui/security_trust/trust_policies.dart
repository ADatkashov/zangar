import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../security_trust/trust_api.dart';
import '../../security_trust/trust_policy_models.dart';
import '../admins/admin_parts.dart';
import 'trust_dialog.dart';
import 'trust_parts.dart';
import 'trust_strings.dart';

ZStatusBadge _status(TrustStrings s, String status) => ZStatusBadge(
  kind: switch (status) {
    'PENDING' => ZStatusKind.pending,
    'APPROVED' => ZStatusKind.success,
    _ => ZStatusKind.neutral,
  },
  label: s['policyStatus.$status'],
);

/// Every security policy and what is in force. The texts are records: the server enforces none of them.
class TrustPoliciesView extends StatefulWidget {
  const TrustPoliciesView({super.key, required this.api, required this.canManage, required this.operator});
  final TrustApi api;
  final bool canManage;

  /// Subject of the signed-in operator: their own draft offers no approval.
  final String? operator;

  @override
  State<TrustPoliciesView> createState() => _TrustPoliciesViewState();
}

class _TrustPoliciesViewState extends State<TrustPoliciesView> {
  int _version = 0;

  Future<void> _open(String key) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PolicyPage(api: widget.api, policyKey: key, canManage: widget.canManage, operator: widget.operator),
      ),
    );
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    final muted = ZangarColors.of(context).muted;
    return TrustLoader<List<PolicySummary>>(
      version: _version,
      load: widget.api.policies,
      builder: (context, policies, _) => ListView(
        key: const Key('policies-list'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: Text(s['policiesNote'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: muted)),
          ),
          for (final p in policies)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ZCard(
                key: Key('policy-${p.key}'),
                onTap: () => _open(p.key),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(s['policy.${p.key}'], style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: ZSpace.xs),
                    Text(
                      p.inForceVersion == null
                          ? s['policyNone']
                          : '${s.fill('version', {'v': p.inForceVersion!})} · ${p.inForceTitle}',
                    ),
                    if (p.pendingVersion != null) ...[
                      const SizedBox(height: ZSpace.xs),
                      TrustBadges([_status(s, 'PENDING')]),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class PolicyPage extends StatefulWidget {
  const PolicyPage({super.key, required this.api, required this.policyKey, required this.canManage, required this.operator});
  final TrustApi api;
  final String policyKey;
  final bool canManage;
  final String? operator;

  @override
  State<PolicyPage> createState() => _PolicyPageState();
}

class _PolicyPageState extends State<PolicyPage> {
  int _version = 0;
  bool _busy = false;

  Future<void> _run(Future<void> Function() change) async {
    setState(() => _busy = true);
    final reload = await runTrustChange(context, change);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (reload) _version++;
    });
  }

  /// A new version, starting from the newest text so that an edit does not have to be retyped.
  Future<void> _draft(PolicyDetail policy) async {
    final s = TrustStrings.of(context);
    var title = policy.versions.isEmpty ? '' : policy.versions.first.title;
    var body = policy.versions.isEmpty ? '' : policy.versions.first.body;
    final reason = await showTrustDialog(
      context,
      title: s['policy.${policy.key}'],
      body: s['policySecondOperator'],
      confirm: s['newVersion'],
      valid: () => title.trim().isNotEmpty && body.trim().isNotEmpty,
      fields: (refresh) => [
        TextFormField(
          key: const Key('policy-title'),
          initialValue: title,
          maxLength: 200,
          decoration: InputDecoration(labelText: s['policyTitle']),
          onChanged: (v) => refresh(() => title = v),
        ),
        TextFormField(
          key: const Key('policy-body'),
          initialValue: body,
          maxLength: 20000,
          minLines: 6,
          maxLines: 14,
          decoration: InputDecoration(labelText: s['policyBody'], alignLabelWithHint: true),
          onChanged: (v) => refresh(() => body = v),
        ),
      ],
    );
    if (reason == null || !mounted) return;
    await _run(() => widget.api.draftPolicy(policy.key, basedOn: policy.latestVersion, title: title, body: body, reason: reason));
  }

  Future<void> _restore(PolicyDetail policy, PolicyVersion v) async {
    final s = TrustStrings.of(context);
    final reason = await showTrustDialog(
      context,
      title: s.fill('policyRestoreTitle', {'v': v.version}),
      body: s['policySecondOperator'],
      confirm: s['policyRestore'],
    );
    if (reason == null || !mounted) return;
    await _run(() => widget.api.draftPolicy(policy.key, basedOn: policy.latestVersion, restoredFrom: v.version, reason: reason));
  }

  Future<void> _decide(PolicyVersion v, String decision) async {
    final s = TrustStrings.of(context);
    final reason = await showTrustDialog(
      context,
      title: s.fill('version', {'v': v.version}),
      confirm: s[decision == 'APPROVED' ? 'policyApprove' : 'policyReject'],
    );
    if (reason == null || !mounted) return;
    await _run(() => widget.api.decidePolicy(widget.policyKey, v.version, decision: decision, reason: reason));
  }

  String _who(TrustStrings s, String subject, DateTime at) => '${trustWhen(s, at)} · ${shortId(subject)}';

  Widget _card(TrustStrings s, PolicyDetail policy, PolicyVersion v) {
    final mine = v.author == widget.operator;
    final actions = [
      if (widget.canManage && v.status == 'PENDING') ...[
        TextButton(
          key: Key('policy-reject-${v.version}'),
          onPressed: _busy ? null : () => _decide(v, 'REJECTED'),
          child: Text(s['policyReject']),
        ),
        if (!mine)
          OutlinedButton(
            key: Key('policy-approve-${v.version}'),
            style: inlineButton,
            onPressed: _busy ? null : () => _decide(v, 'APPROVED'),
            child: Text(s['policyApprove']),
          ),
      ],
      if (widget.canManage && !policy.hasPending && v.status == 'APPROVED' && !v.inForce)
        TextButton(
          key: Key('policy-restore-${v.version}'),
          onPressed: _busy ? null : () => _restore(policy, v),
          child: Text(s['policyRestore']),
        ),
    ];
    return ZCard(
      key: Key('policy-version-${v.version}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${s.fill('version', {'v': v.version})} · ${v.title}', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: ZSpace.xs),
          TrustBadges([
            _status(s, v.status),
            if (v.inForce) ZStatusBadge(kind: ZStatusKind.confirmed, label: s['policyInForce']),
          ]),
          const SizedBox(height: ZSpace.sm),
          SelectableText(v.body),
          if (v.restoredFrom != null) TrustLine(s['policyRestoredFrom'], s.fill('version', {'v': v.restoredFrom!})),
          TrustLine(s['policyAuthor'], _who(s, v.author, v.createdAt)),
          TrustLine(s['reasonShort'], v.reason),
          if (v.decidedBy != null) TrustLine(s['policyStatus.${v.status}'], _who(s, v.decidedBy!, v.decidedAt!)),
          if (v.decisionReason != null) TrustLine(s['reasonShort'], v.decisionReason!),
          if (widget.canManage && v.status == 'PENDING' && mine)
            Padding(padding: const EdgeInsets.only(top: ZSpace.xs), child: Text(s['policySecondOperator'])),
          if (actions.isNotEmpty) Wrap(alignment: WrapAlignment.end, spacing: ZSpace.sm, children: actions),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    return TrustPageScaffold(
      title: s['policy.${widget.policyKey}'],
      child: TrustLoader<PolicyDetail>(
        version: _version,
        load: () => widget.api.policy(widget.policyKey),
        builder: (context, policy, _) => ListView(
          key: const Key('policy-versions'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            if (widget.canManage && !policy.hasPending)
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                  key: const Key('policy-new'),
                  style: inlineButton,
                  onPressed: _busy ? null : () => _draft(policy),
                  child: Text(s['policyWrite']),
                ),
              ),
            if (policy.versions.isEmpty)
              ZStateView(key: const Key('policy-empty'), icon: Icons.description_outlined, title: s['policyNone']),
            for (final v in policy.versions)
              Padding(padding: const EdgeInsets.only(top: ZSpace.sm), child: _card(s, policy, v)),
          ],
        ),
      ),
    );
  }
}
