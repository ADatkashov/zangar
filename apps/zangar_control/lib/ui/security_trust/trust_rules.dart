import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../security_trust/trust_api.dart';
import '../../security_trust/trust_models.dart';
import '../admins/admin_parts.dart';
import 'trust_dialog.dart';
import 'trust_parts.dart';
import 'trust_strings.dart';

/// Risk rules in force. A change creates the next version; no mode blocks an account. ENFORCE is offered only where
/// the server says it can refuse the rule's action.
class TrustRulesView extends StatefulWidget {
  const TrustRulesView({super.key, required this.api, required this.canManage});
  final TrustApi api;
  final bool canManage;

  @override
  State<TrustRulesView> createState() => _TrustRulesViewState();
}

class _TrustRulesViewState extends State<TrustRulesView> {
  int _version = 0;
  bool _busy = false;

  Future<void> _change(RiskRule rule) async {
    final s = TrustStrings.of(context);
    var mode = rule.mode;
    var threshold = '${rule.threshold}';
    var window = '${rule.windowMinutes}';
    bool within(String v, int min, int max) {
      final n = int.tryParse(v);
      return n != null && n >= min && n <= max;
    }

    Widget number(String id, String label, String initial, ValueChanged<String> onChanged) => TextFormField(
      key: Key('rule-$id'),
      initialValue: initial,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      maxLength: 5,
      decoration: InputDecoration(labelText: label, counterText: ''),
      onChanged: onChanged,
    );
    final reason = await showTrustDialog(
      context,
      title: s[rule.key],
      body: rule.enforceable ? '${s['rulesNote']}\n${s['enforce.${rule.key}']}' : s['rulesNote'],
      confirm: s['newVersion'],
      valid: () => within(threshold, 2, 10000) && within(window, 5, 43200),
      fields: (refresh) => [
        CodeField(
          key: const Key('rule-mode'),
          label: s['mode'],
          value: mode,
          labels: s.options([for (final m in ruleModes) if (m != 'ENFORCE' || rule.enforceable) m]),
          onChanged: (v) => refresh(() => mode = v),
        ),
        number('threshold', s['threshold'], threshold, (v) => refresh(() => threshold = v)),
        number('window', s['window'], window, (v) => refresh(() => window = v)),
      ],
    );
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    final reload = await runTrustChange(
      context,
      () => widget.api.changeRule(
        rule.key,
        mode: mode,
        threshold: int.parse(threshold),
        windowMinutes: int.parse(window),
        reason: reason,
        version: rule.version,
      ),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (reload) _version++;
    });
  }

  void _history(String key) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => RuleHistoryPage(api: widget.api, ruleKey: key)),
  );

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    final muted = ZangarColors.of(context).muted;
    return TrustLoader<List<RiskRule>>(
      version: _version,
      load: widget.api.rules,
      builder: (context, rules, _) => rules.isEmpty
          ? ZStateView(key: const Key('rules-empty'), icon: Icons.rule, title: s['rulesEmpty'])
          : ListView(
              key: const Key('rules-list'),
              padding: const EdgeInsets.all(ZSpace.md),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: ZSpace.sm),
                  child: Text(s['rulesNote'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: muted)),
                ),
                for (final rule in rules)
                  Padding(
                    padding: const EdgeInsets.only(bottom: ZSpace.sm),
                    child: RuleCard(
                      rule: rule,
                      title: s[rule.key],
                      actions: [
                        TextButton(
                          key: Key('rule-history-${rule.key}'),
                          onPressed: () => _history(rule.key),
                          child: Text(s['ruleHistory']),
                        ),
                        if (widget.canManage)
                          OutlinedButton(
                            key: Key('rule-change-${rule.key}'),
                            style: inlineButton,
                            onPressed: _busy ? null : () => _change(rule),
                            child: Text(s['change']),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

class RuleCard extends StatelessWidget {
  const RuleCard({super.key, required this.rule, required this.title, this.actions = const []});
  final RiskRule rule;
  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    final t = Theme.of(context).textTheme;
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: t.titleSmall),
          const SizedBox(height: ZSpace.xs),
          TrustBadges([statusBadge(s, rule.mode)]),
          const SizedBox(height: ZSpace.xs),
          Text(s.fill('ruleLine', {'threshold': rule.threshold, 'window': rule.windowMinutes})),
          TrustLine(
            s.fill('version', {'v': rule.version}),
            '${trustWhen(s, rule.createdAt)} · ${rule.changedBy == 'system' ? s['system'] : shortId(rule.changedBy)}',
          ),
          TrustLine(s['reasonShort'], rule.reason),
          if (actions.isNotEmpty) Wrap(alignment: WrapAlignment.end, spacing: ZSpace.sm, children: actions),
        ],
      ),
    );
  }
}

class RuleHistoryPage extends StatelessWidget {
  const RuleHistoryPage({super.key, required this.api, required this.ruleKey});
  final TrustApi api;
  final String ruleKey;

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    return TrustPageScaffold(
      title: '${s['ruleHistory']}: ${s[ruleKey]}',
      child: TrustLoader<List<RiskRule>>(
        load: () => api.ruleHistory(ruleKey),
        builder: (context, versions, _) => ListView(
          key: const Key('rule-versions'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            for (final v in versions)
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: RuleCard(rule: v, title: s.fill('version', {'v': v.version})),
              ),
          ],
        ),
      ),
    );
  }
}
