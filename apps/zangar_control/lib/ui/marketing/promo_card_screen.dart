import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart' show Perm;
import '../../admin/access_scope.dart';
import '../../marketing/promo_edit_api.dart';
import '../form_page.dart';
import '../localization/loc.dart';
import 'marketing_format.dart';
import 'marketing_lists.dart';
import 'promo_form.dart';
import 'promo_model.dart';
import 'promo_preview.dart';

/// Promo code card (slots 085/086): terms and usage as the server returns them, with edit, deactivate and activate.
class PromoCardScreen extends StatefulWidget {
  const PromoCardScreen({super.key, required this.api, required this.id});
  final PromoEditApi api;
  final String id;

  @override
  State<PromoCardScreen> createState() => _PromoCardScreenState();
}

class _PromoCardScreenState extends State<PromoCardScreen> {
  PromoCard? _promo;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final p = PromoCard(await widget.api.get(widget.id));
      if (mounted) setState(() => _promo = p);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _change(Future<Map<String, dynamic>> Function(String) call) async {
    final l = Loc.of(context);
    setState(() => _busy = true);
    try {
      final p = PromoCard(await call(widget.id));
      if (mounted) setState(() => _promo = p);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(promoFailureText(l, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deactivate() async {
    final l = Loc.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l['prDeactivate']),
        content: Text(l['prDeactivateConfirm']),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l['cancel'])),
          FilledButton(key: const Key('pr-deactivate-yes'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(l['prDeactivate'])),
        ],
      ),
    );
    if (yes == true && mounted) await _change(widget.api.deactivate);
  }

  Future<void> _edit(PromoCard p) async {
    final saved = await pushFormPage(context, PromoForm(api: widget.api, promo: p));
    if (saved == true && mounted) await _load();
  }

  Widget _row(BuildContext context, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted))),
      const SizedBox(width: ZSpace.sm),
      Expanded(child: Text(value, textAlign: TextAlign.end)),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final p = _promo;
    final canWrite = AccessScope.can(context, Perm.marketingWrite);
    final status = p?.status(DateTime.now());
    return Scaffold(
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconButton(key: const Key('pr-back'), icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).pop()),
            Expanded(child: Text(l['prCardTitle'], style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
          Expanded(
            child: p == null
                ? _error == null
                      ? const Center(child: CircularProgressIndicator())
                      : ZErrorState(key: const Key('pr-error'), title: l['mcLoadFailed'], message: promoFailureText(l, _error!), retryLabel: l['retry'], onRetry: _load)
                : ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
                    PromoPreview(code: p.code, kind: p.kind, value: p.value, minOrderTenge: p.minOrderTenge),
                    const SizedBox(height: ZSpace.sm),
                    Align(alignment: Alignment.centerLeft, child: ZStatusBadge(key: const Key('pr-status'), kind: marketingStatusKind(status!), label: codeLabel(l, 'mcSt', status))),
                    const SizedBox(height: ZSpace.sm),
                    ZCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(l['prParams'], style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      _row(context, l['prKind'], p.kind == 'percent' ? '${l['prPercent']} (${p.value}%)' : '${l['prFixed']} (${tenge(p.value)})'),
                      _row(context, l['mcPromoMinOrder'], tenge(p.minOrderTenge)),
                      if (p.maxDiscountTenge != null) _row(context, l['prMaxDiscount'], tenge(p.maxDiscountTenge!)),
                      _row(context, l['prTotalLimit'], p.totalLimit == null ? l['prUnlimited'] : spaced(p.totalLimit!)),
                      _row(context, l['prPerUser'], '${p.perUserLimit}'),
                      _row(context, l['mcPromoUsed'], spaced(p.used)),
                      _row(context, l['mcPromoBudget'], p.budgetTenge == null ? l['prUnlimited'] : tenge(p.budgetTenge!)),
                      _row(context, l['mcPromoSpent'], tenge(p.spentTenge)),
                      _row(context, l['prReserved'], tenge(p.reservedTenge)),
                      _row(context, l['prPeriod'], '${dateTime(p.startsAt.toLocal())} – ${dateTime(p.endsAt.toLocal())}'),
                      _row(context, l['prAudience'], codeLabel(l, 'prAud', p.audienceRule)),
                      _row(context, l['prFunding'], codeLabel(l, 'prFund', p.funding)),
                      _row(context, l['prStackable'], p.stackable ? l['prYes'] : l['prNo']),
                      if (p.serviceCode != null) _row(context, l['prService'], p.serviceCode!),
                    ])),
                    if (canWrite) ...[
                      const SizedBox(height: ZSpace.md),
                      if (p.active) ...[
                        FilledButton.icon(key: const Key('pr-edit'), onPressed: _busy ? null : () => _edit(p), icon: const Icon(Icons.edit_outlined), label: Text(l['prEdit'])),
                        const SizedBox(height: ZSpace.xs),
                        OutlinedButton(key: const Key('pr-deactivate'), onPressed: _busy ? null : _deactivate, child: Text(l['prDeactivate'])),
                      ] else
                        FilledButton(key: const Key('pr-activate'), onPressed: _busy ? null : () => _change(widget.api.activate), child: Text(l['prActivate'])),
                    ],
                  ]),
          ),
        ]),
      ),
    );
  }
}
