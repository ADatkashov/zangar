import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../marketing/marketing_api.dart';
import 'biz_chrome.dart';
import 'biz_kit.dart';
import 'marketing_screen.dart';
import 'price_format.dart';
import 'strings.dart';

String _value(PromoCode p) => p.kind == 'percent' ? '−${p.value} %' : '−${formatPrice(p.value)}';

String _date(BuildContext context, DateTime d) => MaterialLocalizations.of(context).formatShortDate(d);

/// What the server's flags and period say about the code now.
Widget _state(BuildContext context, Strings s, PromoCode p) {
  final z = ZangarColors.of(context);
  final now = CityTime.now();
  final (key, colors) = !p.active
      ? ('mktInactive', z.neutral)
      : now.isAfter(p.endsAt)
      ? ('mktEnded', z.neutral)
      : now.isBefore(p.startsAt)
      ? ('mktScheduled', z.pending)
      : ('mktActive', z.success);
  return BizChip(s[key], colors);
}

String _failure(Strings s, Object error) {
  if (error is! MarketingException) return s['mktNoConnection'];
  return switch (error.code) {
    'promo_code_exists' => s['mktExists'],
    'invalid_promo' || 'invalid_period' => s['mktInvalid'],
    'feature_disabled' => s['mktOff'],
    'insufficient_role' => s['mktForbidden'],
    _ => s['mktFailed'],
  };
}

class PromoList extends StatelessWidget {
  const PromoList({super.key, required this.api});
  final MarketingApi api;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final canWrite = PartnerAccessScope.of(context).canWriteOffers;
    return MarketingLoad<List<PromoCode>>(
      load: api.promos,
      builder: (context, codes, reload) {
        Future<void> open(Widget screen) async {
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
          await reload();
        }

        return ListView(
          key: const Key('mkt-promos'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.xl),
          children: [
            BizNote(s['mktNotApplied'], warning: true),
            const SizedBox(height: ZSpace.sm),
            Text(s['mktFunded'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
            const SizedBox(height: ZSpace.md),
            if (canWrite) ...[
              FilledButton.icon(
                key: const Key('mkt-new'),
                icon: const Icon(Icons.add),
                label: Text(s['mktNewCode']),
                onPressed: () => open(PromoFormScreen(api: api)),
              ),
              const SizedBox(height: ZSpace.md),
            ],
            if (codes.isEmpty) ZEmptyState(key: const Key('mkt-empty'), title: s['mktNoCodes']),
            for (final p in codes)
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: _PromoCard(key: Key('mkt-code-${p.id}'), promo: p, onTap: () => open(PromoDetailScreen(api: api, promo: p))),
              ),
          ],
        );
      },
    );
  }
}

/// The status wraps under the code at large text instead of squeezing it.
class _PromoCard extends StatelessWidget {
  const _PromoCard({super.key, required this.promo, required this.onTap});
  final PromoCode promo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final muted = t.bodySmall?.copyWith(color: ZangarColors.of(context).muted);
    return BizCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: ZSpace.sm,
                runSpacing: ZSpace.xs,
                children: [
                  Text('${promo.code}  ${_value(promo)}', style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  _state(context, s, promo),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Text('${_date(context, promo.startsAt)} – ${_date(context, promo.endsAt)}', style: muted),
              Text('${s['mktUses']}: ${promo.redemptions}', style: muted),
            ],
          ),
        ),
      ),
    );
  }
}

class PromoDetailScreen extends StatefulWidget {
  const PromoDetailScreen({super.key, required this.api, required this.promo});
  final MarketingApi api;
  final PromoCode promo;

  @override
  State<PromoDetailScreen> createState() => _PromoDetailScreenState();
}

class _PromoDetailScreenState extends State<PromoDetailScreen> {
  late PromoCode _promo = widget.promo;
  bool _busy = false;

  Future<void> _deactivate() async {
    final s = Strings.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        content: Text(s['mktDeactivateAsk']),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s['mktKeep'])),
          TextButton(key: const Key('mkt-deactivate-yes'), onPressed: () => Navigator.of(context).pop(true), child: Text(s['mktDeactivate'])),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final next = await widget.api.deactivate(_promo.id);
      if (mounted) setState(() => _promo = next);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_failure(s, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final p = _promo;
    final canWrite = PartnerAccessScope.of(context).canWriteOffers;
    String money(int? v) => v == null ? '—' : formatPrice(v);
    return Scaffold(
      appBar: BizAppBar(title: Text(p.code)),
      body: MarketingLoad<List<PromoRedemption>>(
        load: () => widget.api.redemptions(p.id),
        builder: (context, history, _) => ListView(
          key: const Key('mkt-detail'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            BizNote(s['mktNotApplied'], warning: true),
            const SizedBox(height: ZSpace.md),
            BizCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: ZSpace.sm,
                    children: [
                      Text(_value(p), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      _state(context, s, p),
                    ],
                  ),
                  MarketingFact(
                    s['mktFor'],
                    s[switch (p.audienceRule) {
                      'first_order' => 'mktFirst',
                      'repeat_order' => 'mktAgain',
                      _ => 'mktAny',
                    }],
                  ),
                  MarketingFact(s['mktStart'], _date(context, p.startsAt)),
                  MarketingFact(s['mktEnd'], _date(context, p.endsAt)),
                  MarketingFact(s['mktMinOrder'], formatPrice(p.minOrder)),
                  if (p.kind == 'percent') MarketingFact(s['mktMaxDiscount'], money(p.maxDiscount)),
                  MarketingFact(s['mktTotalLimit'], p.totalLimit == null ? '—' : '${p.totalLimit}'),
                  MarketingFact(s['mktPerUser'], '${p.perUserLimit}'),
                  MarketingFact(s['mktBudget'], money(p.budget)),
                  MarketingFact(s['mktUses'], '${p.redemptions}'),
                  MarketingFact(s['mktReserved'], formatPrice(p.reserved)),
                  MarketingFact(s['mktSpent'], formatPrice(p.spent)),
                ],
              ),
            ),
            SectionTitle(s['mktHistory']),
            const SizedBox(height: ZSpace.sm),
            if (history.isEmpty)
              BizCard(child: Text(s['mktNoHistory'], key: const Key('mkt-no-history')))
            else
              BizRows(
                children: [
                  for (final r in history)
                    BizRow(
                      title: '${s['mktOrderAmount']} ${formatPrice(r.orderAmount)} · ${s['mktDiscount']} ${formatPrice(r.discount)}',
                      subtitle:
                          '${_date(context, r.createdAt)} · ${s[switch (r.status) {
                            'redeemed' => 'mktStateRedeemed',
                            'released' => 'mktStateReleased',
                            'reversed' => 'mktStateReversed',
                            _ => 'mktStateReserved',
                          }]}',
                    ),
                ],
              ),
            if (canWrite && p.active) ...[
              const SizedBox(height: ZSpace.lg),
              OutlinedButton(key: const Key('mkt-deactivate'), onPressed: _busy ? null : _deactivate, child: Text(s['mktDeactivate'])),
            ],
          ],
        ),
      ),
    );
  }
}

class PromoFormScreen extends StatefulWidget {
  const PromoFormScreen({super.key, required this.api});
  final MarketingApi api;

  @override
  State<PromoFormScreen> createState() => _PromoFormScreenState();
}

/// The server's code format (`mkt_promo_code.code`).
final _codeFormat = RegExp(r'^[A-Z0-9][A-Z0-9_-]{2,31}$');
const _audiences = ['any', 'first_order', 'repeat_order'];

class _PromoFormScreenState extends State<PromoFormScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _discount = TextEditingController();
  final _minOrder = TextEditingController();
  final _maxDiscount = TextEditingController();
  final _total = TextEditingController();
  final _perUser = TextEditingController();
  final _budget = TextEditingController();
  bool _percent = true;
  int _audience = 0;
  late DateTime _start = DateUtils.dateOnly(CityTime.now());
  late DateTime _end = DateUtils.addDaysToDate(_start, 30);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_code, _discount, _minOrder, _maxDiscount, _total, _perUser, _budget]) {
      c.dispose();
    }
    super.dispose();
  }

  static int? _number(TextEditingController c) => int.tryParse(c.text.trim());

  Future<void> _pick(DateTime initial, ValueChanged<DateTime> set) async {
    final today = DateUtils.dateOnly(CityTime.now());
    final picked = await showDatePicker(context: context, initialDate: initial, firstDate: today, lastDate: DateTime(today.year + 2, 12, 31));
    if (picked != null && mounted) setState(() => set(picked));
  }

  Future<void> _submit() async {
    final s = Strings.of(context);
    if (!_form.currentState!.validate()) return;
    final end = DateTime(_end.year, _end.month, _end.day, 23, 59);
    if (_end.isBefore(_start) || !end.isAfter(CityTime.now())) {
      setState(() => _error = s['mktBadPeriod']);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.create(
        PromoDraft(
          code: _code.text.trim().toUpperCase(),
          kind: _percent ? 'percent' : 'fixed',
          value: _number(_discount)!,
          audienceRule: _audiences[_audience],
          startsAt: _start,
          endsAt: end,
          minOrder: _number(_minOrder),
          maxDiscount: _percent ? _number(_maxDiscount) : null,
          totalLimit: _number(_total),
          perUserLimit: _number(_perUser),
          budget: _number(_budget),
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _failure(s, e);
        });
      }
    }
  }

  Widget _field(
    String key,
    TextEditingController c,
    String label, {
    String? helper,
    bool required = false,
    int min = 1,
    int? max,
    String error = 'mktBadNumber',
  }) {
    final s = Strings.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.md),
      child: TextFormField(
        key: Key(key),
        controller: c,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label, helperText: helper, helperMaxLines: 3, errorMaxLines: 3),
        validator: (text) {
          if ((text ?? '').trim().isEmpty) return required ? s[error] : null;
          final v = _number(c);
          return v == null || v < min || (max != null && v > max) ? s[error] : null;
        },
      ),
    );
  }

  Widget _dateButton(String key, String label, DateTime value, ValueChanged<DateTime> set) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.sm),
    child: OutlinedButton.icon(
      key: Key(key),
      icon: const Icon(Icons.date_range),
      label: Text('$label: ${_date(context, value)}', textAlign: TextAlign.center),
      onPressed: () => _pick(value, set),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: BizAppBar(title: Text(s['mktNewCode'])),
      body: Form(
        key: _form,
        // Not lazy: every field must stay mounted to be validated.
        child: SingleChildScrollView(
          key: const Key('mkt-form'),
          padding: const EdgeInsets.all(ZSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BizNote(s['mktNotApplied'], warning: true),
              const SizedBox(height: ZSpace.md),
              TextFormField(
                key: const Key('mkt-code-field'),
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                decoration: InputDecoration(labelText: s['mktCode'], helperText: s['mktCodeHint'], helperMaxLines: 3),
                validator: (text) => _codeFormat.hasMatch((text ?? '').trim().toUpperCase()) ? null : s['mktBadCode'],
              ),
              const SizedBox(height: ZSpace.md),
              BizSegments(
                labels: [s['mktPercent'], s['mktFixed']],
                keys: const [Key('mkt-percent'), Key('mkt-fixed')],
                selected: _percent ? 0 : 1,
                onSelected: (i) => setState(() => _percent = i == 0),
              ),
              const SizedBox(height: ZSpace.md),
              _field('mkt-value', _discount, s['mktValue'], required: true, max: _percent ? 100 : null, error: 'mktBadValue'),
              Text(s['mktFor'], style: t.titleSmall),
              BizPills(
                labels: [s['mktAny'], s['mktFirst'], s['mktAgain']],
                selected: _audience,
                onSelected: (i) => setState(() => _audience = i),
              ),
              const SizedBox(height: ZSpace.md),
              _dateButton('mkt-start', s['mktStart'], _start, (d) => _start = d),
              _dateButton('mkt-end', s['mktEnd'], _end, (d) => _end = d),
              SectionTitle(s['mktOptional']),
              const SizedBox(height: ZSpace.md),
              _field('mkt-min-order', _minOrder, s['mktMinOrder'], min: 0),
              if (_percent) _field('mkt-max-discount', _maxDiscount, s['mktMaxDiscount']),
              _field('mkt-total', _total, s['mktTotalLimit']),
              _field('mkt-per-user', _perUser, s['mktPerUser'], helper: s['mktPerUserDefault'], max: 1000, error: 'mktBadPerUser'),
              _field('mkt-budget', _budget, s['mktBudget']),
              if (_error != null) ...[
                BizNote(_error!, warning: true, icon: Icons.error_outline),
                const SizedBox(height: ZSpace.md),
              ],
              FilledButton(key: const Key('mkt-create'), onPressed: _busy ? null : _submit, child: Text(s['mktCreate'])),
            ],
          ),
        ),
      ),
    );
  }
}
