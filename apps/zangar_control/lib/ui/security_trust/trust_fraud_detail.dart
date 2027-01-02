import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../security_trust/trust_api.dart';
import '../../security_trust/trust_models.dart';
import '../admins/admin_parts.dart';
import 'trust_dialog.dart';
import 'trust_parts.dart';
import 'trust_strings.dart';

/// Signals and history of one case; an open case can be decided once.
class FraudCasePage extends StatefulWidget {
  const FraudCasePage({super.key, required this.api, required this.id, required this.canManage});
  final TrustApi api;
  final String id;
  final bool canManage;

  @override
  State<FraudCasePage> createState() => _FraudCasePageState();
}

class _FraudCasePageState extends State<FraudCasePage> {
  int _version = 0;
  bool _busy = false;

  Future<void> _decide(String decision, String title, String question) async {
    final s = TrustStrings.of(context);
    final reason = await showTrustDialog(context, title: title, body: '$question\n${s['decisionNote']}', confirm: title);
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    final reload = await runTrustChange(context, () => widget.api.decide(widget.id, decision: decision, reason: reason));
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (reload) _version++;
    });
  }

  Widget _decisions(TrustStrings s) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: ZSpace.md),
      Wrap(
        spacing: ZSpace.sm,
        runSpacing: ZSpace.sm,
        children: [
          FilledButton(
            key: const Key('case-confirm'),
            style: inlineButton,
            onPressed: _busy ? null : () => _decide('CONFIRMED', s['confirmFraud'], s['confirmFraudAsk']),
            child: Text(s['confirmFraud']),
          ),
          OutlinedButton(
            key: const Key('case-false-positive'),
            style: inlineButton,
            onPressed: _busy ? null : () => _decide('FALSE_POSITIVE', s['falsePositive'], s['falsePositiveAsk']),
            child: Text(s['falsePositive']),
          ),
        ],
      ),
      const SizedBox(height: ZSpace.xs),
      Text(s['decisionNote'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
    ],
  );

  Widget _card(Key key, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.sm),
    child: ZCard(key: key, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
  );

  Widget _body(TrustStrings s, FraudDetail d) {
    final c = d.fraudCase;
    final t = Theme.of(context).textTheme;
    return ListView(
      key: const Key('case-body'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        _card(const Key('case-head'), [
          Text(s[c.ruleKey], style: t.titleLarge),
          const SizedBox(height: ZSpace.sm),
          TrustBadges([statusBadge(s, c.status)]),
          TrustLine(s['subject'], c.subjectId),
          TrustLine(s['created'], trustWhen(s, c.createdAt)),
          TrustLine(s['updated'], trustWhen(s, c.updatedAt)),
          if (widget.canManage && c.open) _decisions(s),
          const SizedBox(height: ZSpace.xs),
          Text(s['restrictNote'], style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
        ]),
        Text(s['signals'], style: t.titleMedium),
        const SizedBox(height: ZSpace.sm),
        if (d.signals.isEmpty) Text(s['noSignals']),
        for (final (n, signal) in d.signals.indexed)
          _card(Key('signal-$n'), [
            Text(s[signal.ruleKey], style: t.titleSmall),
            Text(
              s.fill('signal', {
                'v': signal.ruleVersion,
                'observed': signal.observed,
                'window': signal.windowMinutes,
                'threshold': signal.threshold,
              }),
            ),
            TrustLine(s['when'], trustWhen(s, signal.createdAt)),
            if (signal.facts.isNotEmpty) ...[
              Text(s['facts'], style: t.labelMedium),
              for (final fact in signal.facts) Text(fact, style: t.bodySmall),
            ],
          ]),
        Text(s['history'], style: t.titleMedium),
        const SizedBox(height: ZSpace.sm),
        for (final (n, event) in d.history.indexed)
          _card(Key('case-history-$n'), [
            Text(s[event.status], style: t.titleSmall),
            TrustLine(s['when'], trustWhen(s, event.createdAt)),
            TrustLine(s['actorShort'], event.actor == 'system' ? s['system'] : shortId(event.actor)),
            Text(event.reason),
          ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    return TrustPageScaffold(
      title: s['caseDetail'],
      child: TrustLoader<FraudDetail>(
        version: _version,
        load: () => widget.api.fraudCase(widget.id),
        builder: (context, data, _) => _body(s, data),
      ),
    );
  }
}
