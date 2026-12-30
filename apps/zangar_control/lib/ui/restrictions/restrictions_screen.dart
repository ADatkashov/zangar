import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../disputes/models.dart';
import '../../restrictions/restrictions_api.dart';
import '../admins/admin_parts.dart';
import '../paged_view.dart';
import '../security_trust/trust_dialog.dart';
import '../strings.dart' show formatWhen;
import 'restriction_strings.dart';

/// Restrictions and appeals: filters, a paged list, lifting and deciding appeals, each confirmed with a reason.
class RestrictionsScreen extends StatefulWidget {
  const RestrictionsScreen({super.key, required this.api, required this.kinds});
  final RestrictionsApi api;

  /// client and/or specialist: what this operator may restrict.
  final List<String> kinds;

  @override
  State<RestrictionsScreen> createState() => _RestrictionsScreenState();
}

class _RestrictionsScreenState extends State<RestrictionsScreen> {
  String? _kind;
  String? _state = 'active';
  bool _pending = false;
  Restriction? _history;
  int _version = 0;

  String _name(RestrictionStrings s, Restriction r) => r.subjectName ?? s['unnamed'];

  Future<void> _change(String title, String body, Future<void> Function(String reason) change) async {
    final s = RestrictionStrings.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final reason = await showTrustDialog(context, title: title, body: body, confirm: title);
    if (reason == null) return;
    String outcome;
    try {
      await change(reason);
      outcome = s['done'];
    } on Object catch (e) {
      outcome = e is ControlApiException && e.status == 409 ? s['conflict'] : s['failed'];
    }
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(outcome)));
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final s = RestrictionStrings.of(context);
    final history = _history;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: history == null ? _filters(s) : _historyHeader(s, history),
        ),
        Expanded(
          child: PagedView<Restriction>(
            key: ValueKey((_kind, _state, _pending, history?.subjectId)),
            version: _version,
            fetch: (offset, limit) => widget.api.list(
              subjectType: history?.subjectType ?? _kind,
              subjectId: history?.subjectId,
              state: history != null ? 'all' : _state ?? 'all',
              pendingAppeal: history == null && _pending,
              limit: limit,
              offset: offset,
            ),
            emptyText: s['empty'],
            itemBuilder: (context, r) => _card(s, r),
          ),
        ),
      ],
    );
  }

  Widget _filters(RestrictionStrings s) => Wrap(
    spacing: ZSpace.sm,
    runSpacing: ZSpace.sm,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      if (widget.kinds.length > 1)
        FilterDrop(
          key: const Key('restriction-filter-kind'),
          label: s['type'],
          allLabel: s['all'],
          value: _kind,
          values: {for (final k in widget.kinds) k: s[k]},
          onChanged: (v) => setState(() => _kind = v),
        ),
      FilterDrop(
        key: const Key('restriction-filter-state'),
        label: s['state'],
        allLabel: s['all'],
        value: _state,
        values: {'active': s['active'], 'ended': s['ended']},
        onChanged: (v) => setState(() => _state = v),
      ),
      FilterChip(
        key: const Key('restriction-filter-pending'),
        label: Text(s['pendingOnly']),
        selected: _pending,
        onSelected: (v) => setState(() => _pending = v),
      ),
    ],
  );

  Widget _historyHeader(RestrictionStrings s, Restriction history) => Wrap(
    spacing: ZSpace.sm,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      TextButton.icon(
        key: const Key('restriction-history-back'),
        onPressed: () => setState(() => _history = null),
        icon: const Icon(Icons.arrow_back),
        label: Text(s['back']),
      ),
      Text(s['historyOf'].replaceAll('{name}', _name(s, history)), style: Theme.of(context).textTheme.titleSmall),
    ],
  );

  Widget _card(RestrictionStrings s, Restriction r) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: ZangarColors.of(context).muted);
    String when(DateTime t) => formatWhen(s.lang, t.toLocal());
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: ZSpace.xs),
      child: Text.rich(TextSpan(children: [
        TextSpan(text: '$label: ', style: muted),
        TextSpan(text: value, style: text.bodySmall),
      ])),
    );
    final appeal = r.appeal;
    return ZCard(
      key: Key('restriction-${r.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('${s[r.subjectType]} · ${_name(s, r)}', style: text.titleSmall),
              ZStatusBadge(
                kind: r.active ? ZStatusKind.danger : ZStatusKind.neutral,
                label: r.active ? s['activeOne'] : s['kind.${r.liftKind}'],
              ),
              if (r.appealPending) ZStatusBadge(kind: ZStatusKind.pending, label: '${s['appeal']}: ${s['appeal.pending']}'),
            ],
          ),
          if (r.active) Padding(padding: const EdgeInsets.only(top: ZSpace.xs), child: Text(s['refuses.${r.subjectType}'], style: muted)),
          line(s['since'], when(r.createdAt)),
          line(s['until'], r.expiresAt == null ? s['noExpiry'] : when(r.expiresAt!)),
          line(s['reason'], r.reason ?? s[r.erased ? 'erased' : 'noReason']),
          if (r.source == 'connection_request') Text(s['source.connection_request'], style: muted),
          if (r.partyNote != null) line(s['partyNote'], r.partyNote!),
          if (r.liftedAt != null) line(s['liftedAt'], [when(r.liftedAt!), ?(r.liftReason == 'not_given' ? s['notGiven'] : r.liftReason)].join(' · ')),
          if (appeal != null) line('${s['appeal']} (${s['appeal.${appeal.status}']})', appeal.message ?? s['erased']),
          if (appeal?.decisionReason != null) line(s['decisionReason'], appeal!.decisionReason!),
          const SizedBox(height: ZSpace.sm),
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            children: [
              if (r.appealPending) ...[
                _button(Key('appeal-accept-${r.id}'), s['accept'], () => _change(s['accept'], s['acceptAsk'],
                    (reason) => widget.api.decide(r.id, accept: true, reason: reason))),
                _button(Key('appeal-reject-${r.id}'), s['reject'], () => _change(s['reject'], s['rejectAsk'],
                    (reason) => widget.api.decide(r.id, accept: false, reason: reason))),
              ],
              if (r.active)
                _button(Key('restriction-lift-${r.id}'), s['lift'], () => _change(s['lift'], s['liftAsk'],
                    (reason) => widget.api.lift(r, reason: reason))),
              if (_history == null)
                TextButton(
                  key: Key('restriction-history-${r.id}'),
                  onPressed: () => setState(() => _history = r),
                  child: Text(s['history']),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _button(Key key, String label, VoidCallback onPressed) => OutlinedButton(
    key: key,
    style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 44))),
    onPressed: onPressed,
    child: Text(label),
  );
}
