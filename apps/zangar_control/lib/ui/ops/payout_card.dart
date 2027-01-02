import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../../finance/finance_api.dart';
import '../../realtime/live.dart';
import '../amount_format.dart';
import '../localization/loc.dart';
import '../people_v31.dart';
import '../strings.dart';
import '../wired/failure.dart';
import 'ops_parts.dart';

/// One partner's accruals (V3.1 127:253122): a dialog over the list, a page on a narrow screen.
Future<void> showPayoutCard(BuildContext context, FinanceApi api, FinancePayout partner, {DateTimeRange? range}) {
  if (MediaQuery.sizeOf(context).width < 600) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => OpsPage(
          title: Strings.of(context)['finPayoutDetails'],
          child: PayoutCard(api: api, partner: partner, range: range),
        ),
      ),
    );
  }
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: PayoutCard(api: api, partner: partner, range: range, dialog: true),
      ),
    ),
  );
}

/// The accrual breakdown and ledger entries; further entries are read from the server on demand.
class PayoutCard extends StatefulWidget {
  const PayoutCard({super.key, required this.api, required this.partner, this.range, this.dialog = false});
  final FinanceApi api;
  final FinancePayout partner;
  final DateTimeRange? range;
  final bool dialog;

  static const _page = 20;

  @override
  State<PayoutCard> createState() => _PayoutCardState();
}

class _PayoutCardState extends State<PayoutCard> {
  FinancePayoutDetail? _data;
  final _legs = <FinancePayoutLeg>[];
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<FinancePayoutDetail> _fetch(int offset, int limit) => widget.api.payout(
    widget.partner.partnerId,
    from: widget.range?.start,
    to: widget.range?.end,
    limit: limit,
    offset: offset,
  );

  /// The next page; [again] starts over.
  Future<void> _read({bool again = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final page = await _fetch(again ? 0 : _legs.length, PayoutCard._page);
      if (!mounted) return;
      if (again) _legs.clear();
      _data = page;
      _legs.addAll(page.legs);
    } on Object catch (e) {
      if (!mounted) return;
      _error = e;
    }
    setState(() => _busy = false);
  }

  /// A live signal reads the shown entries again; a failed read keeps what is there.
  Future<void> _refresh() async {
    if (_busy || _data == null) return;
    await silently(() => _fetch(0, _legs.length < PayoutCard._page ? PayoutCard._page : _legs.length), (page) {
      if (!mounted || _busy) return;
      setState(() {
        _data = page;
        _legs
          ..clear()
          ..addAll(page.legs);
      });
    });
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: LiveTopics.finance,
    onRefresh: _refresh,
    child: PeopleTheme(builder: _content),
  );

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.body.copyWith(color: z.inkMuted);
    final p = _data?.partner ?? widget.partner;
    final range = widget.range;
    Widget line(String label, String value, {bool total = false, Key? key}) => Padding(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Expanded(child: Text(label, style: total ? ZV31Text.bodyStrong.copyWith(color: z.ink) : muted)),
          Text(value, style: (total ? ZV31Text.title : ZV31Text.bodyStrong).copyWith(color: z.ink)),
        ],
      ),
    );
    final error = _error;
    return SingleChildScrollView(
      key: const Key('payout-card'),
      padding: EdgeInsets.all(widget.dialog ? 24 : ZSpace.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.dialog) Text(s['finPayoutDetails'], style: ZV31Text.title.copyWith(color: z.ink)),
          const SizedBox(height: 8),
          Text('${p.partnerName} · ${formatTenge(p.netTenge)}. ${l['op.accruals']}', style: muted),
          const SizedBox(height: 8),
          if (range != null) line(l['op.period'], '${opsDay(range.start)} – ${opsDay(range.end)}'),
          line(s['finPayable'], formatTenge(p.payableTenge)),
          line(s['finClawback'], formatTenge(p.clawbackTenge)),
          line(s['finNet'], formatTenge(p.netTenge), total: true),
          if (_data != null) ...[
            const SizedBox(height: 8),
            Text('${s['finLegsTitle']} (${_data!.legsTotal})', style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            if (_legs.isEmpty) Text(s['finPayoutsEmpty'], key: const Key('payout-empty'), style: muted),
            for (final leg in _legs)
              line(
                key: Key('leg-${leg.id}'),
                [
                  leg.kind == 'partner_clawback' ? s['payKindClawback'] : s['payKindPartner'],
                  leg.orderNumber,
                  formatWhen(s.lang, leg.createdAt.toLocal()),
                ].join(' · '),
                '${leg.kind == 'partner_clawback' ? '− ' : ''}${formatTenge(leg.amountTenge)}',
              ),
          ],
          if (error != null) ...[
            Text(failureText(l, error), key: const Key('payout-error'), style: ZV31Text.body.copyWith(color: z.dangerFg)),
            TextButton(key: const Key('payout-retry'), onPressed: () => _read(), child: Text(l['retry'])),
          ] else if (_busy)
            ZV31Skeleton(label: l['pay.v31.loading'], hero: false, rows: 2)
          else if (_data != null && _legs.length < _data!.legsTotal)
            TextButton(
              key: const Key('payout-more'),
              onPressed: () => _read(),
              child: Text('${l['op.showMore']} (${_data!.legsTotal - _legs.length})'),
            ),
          if (widget.dialog) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              key: const Key('payout-close'),
              style: outlineButton(context),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l['close']),
            ),
          ],
        ],
      ),
    );
  }
}
