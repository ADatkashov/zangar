import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../security_trust/trust_api.dart';
import '../../security_trust/trust_models.dart';
import '../admins/admin_parts.dart';
import '../paged_view.dart';
import 'trust_fraud_detail.dart';
import 'trust_parts.dart';
import 'trust_strings.dart';

class TrustFraudView extends StatefulWidget {
  const TrustFraudView({super.key, required this.api, required this.canManage});
  final TrustApi api;
  final bool canManage;

  @override
  State<TrustFraudView> createState() => _TrustFraudViewState();
}

class _TrustFraudViewState extends State<TrustFraudView> {
  String? _status, _rule;
  int _version = 0;

  /// Rule keys of the filter, read from the server; without them only the status filter is shown.
  late final Future<List<String>> _rules = widget.api.rules().then(
    (rules) => [for (final r in rules) r.key],
    onError: (_) => <String>[],
  );

  Future<void> _open(String id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => FraudCasePage(api: widget.api, id: id, canManage: widget.canManage)),
    );
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.sm,
            children: [
              FilterDrop(
                key: const Key('case-filter-status'),
                label: s['status'],
                allLabel: s['all'],
                value: _status,
                values: s.options(caseStatuses),
                onChanged: (v) => setState(() => _status = v),
              ),
              FutureBuilder<List<String>>(
                future: _rules,
                builder: (context, snapshot) => (snapshot.data ?? const []).isEmpty
                    ? const SizedBox.shrink()
                    : FilterDrop(
                        key: const Key('case-filter-rule'),
                        label: s['rule'],
                        allLabel: s['all'],
                        value: _rule,
                        width: 260,
                        values: s.options(snapshot.data!),
                        onChanged: (v) => setState(() => _rule = v),
                      ),
              ),
            ],
          ),
        ),
        Expanded(
          child: PagedView<FraudCase>(
            key: ValueKey((_status, _rule)),
            version: _version,
            fetch: (offset, limit) => widget.api.fraudCases(status: _status, rule: _rule, limit: limit, offset: offset),
            emptyText: s['caseEmpty'],
            forbidden: trustForbidden(s),
            itemBuilder: (context, c) => ZCard(
              key: Key('case-${c.id}'),
              onTap: () => _open(c.id),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s[c.ruleKey], style: Theme.of(context).textTheme.titleSmall),
                        const SizedBox(height: ZSpace.xs),
                        statusBadge(s, c.status),
                        TrustLine(s['subject'], shortId(c.subjectId)),
                        TrustLine(s['created'], trustWhen(s, c.createdAt)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
