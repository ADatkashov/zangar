import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart' show Perm;
import '../../admin/access_scope.dart';
import '../../marketing/promo_edit_api.dart';
import '../form_page.dart';
import '../localization/loc.dart';
import 'marketing_format.dart';
import 'marketing_lists.dart';
import 'phone/phone_parts.dart';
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
    final phone = marketingPhone(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => phone
          ? PhoneDialog(
              title: l['prDeactivate'],
              message: l['prDeactivateConfirm'],
              action: PhoneButton(l['prDeactivate'], buttonKey: const Key('pr-deactivate-yes'), onPressed: () => Navigator.of(ctx).pop(true)),
              back: PhoneButton(l['cancel'], primary: false, onPressed: () => Navigator.of(ctx).pop(false)),
            )
          : AlertDialog(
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
    final saved = await pushFormPage(context, PromoForm(api: widget.api, promo: p), phoneTitle: Loc.of(context)['prEdit'], bare: true);
    if (saved == true && mounted) await _load();
  }

  /// The card as 9630:427022 and 9630:427099 draw it.
  Widget _phoneBody(BuildContext context, PromoCard p, bool canWrite) {
    final l = Loc.of(context);
    final status = p.status(DateTime.now());
    return ListView(
      padding: phoneBodyPadding,
      children: [
        for (final child in [
          PhoneHeading(p.code),
          Align(
            alignment: Alignment.centerLeft,
            child: ZV31StatusTag(key: const Key('pr-status'), codeLabel(l, 'mcSt', status), tone: marketingTone(status), showIcon: false),
          ),
          PhoneHeading(l['prParams']),
          for (final (label, value) in _facts(l, p)) PhoneFact(label, value),
          if (canWrite && p.active) ...[
            PhoneButton(l['prEdit'], buttonKey: const Key('pr-edit'), onPressed: _busy ? null : () => _edit(p)),
            PhoneButton(l['prDeactivate'], buttonKey: const Key('pr-deactivate'), primary: false, onPressed: _busy ? null : _deactivate),
          ],
          if (canWrite && !p.active)
            PhoneButton(l['prActivate'], buttonKey: const Key('pr-activate'), onPressed: _busy ? null : () => _change(widget.api.activate)),
        ])
          Padding(padding: const EdgeInsets.only(bottom: 8), child: child),
      ],
    );
  }

  /// The terms and usage of a code, in the order of both layouts.
  List<(String, String)> _facts(Loc l, PromoCard p) => [
    (l['prKind'], p.kind == 'percent' ? '${l['prPercent']} (${p.value}%)' : '${l['prFixed']} (${tenge(p.value)})'),
    (l['mcPromoMinOrder'], tenge(p.minOrderTenge)),
    if (p.maxDiscountTenge != null) (l['prMaxDiscount'], tenge(p.maxDiscountTenge!)),
    (l['prTotalLimit'], p.totalLimit == null ? l['prUnlimited'] : spaced(p.totalLimit!)),
    (l['prPerUser'], '${p.perUserLimit}'),
    (l['mcPromoUsed'], spaced(p.used)),
    (l['mcPromoBudget'], p.budgetTenge == null ? l['prUnlimited'] : tenge(p.budgetTenge!)),
    (l['mcPromoSpent'], tenge(p.spentTenge)),
    (l['prReserved'], tenge(p.reservedTenge)),
    (l['prPeriod'], '${dateTime(p.startsAt.toLocal())} – ${dateTime(p.endsAt.toLocal())}'),
    (l['prAudience'], codeLabel(l, 'prAud', p.audienceRule)),
    (l['prFunding'], codeLabel(l, 'prFund', p.funding)),
    (l['prStackable'], p.stackable ? l['prYes'] : l['prNo']),
    if (p.serviceCode != null) (l['prService'], p.serviceCode!),
  ];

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
    final phone = marketingPhone(context);
    final Widget? waiting = p != null
        ? null
        : _error == null
        ? const Center(child: CircularProgressIndicator())
        : ZErrorState(key: const Key('pr-error'), title: l['mcLoadFailed'], message: promoFailureText(l, _error!), retryLabel: l['retry'], onRetry: _load);
    if (phone) {
      return PhonePage(
        title: l['prCardTitle'],
        backKey: const Key('pr-back'),
        child: waiting ?? Builder(builder: (context) => _phoneBody(context, p!, canWrite)),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconButton(key: const Key('pr-back'), icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).pop()),
            Expanded(child: Text(l['prCardTitle'], style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
          Expanded(
            child: waiting ?? ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
                    PromoPreview(code: p!.code, kind: p.kind, value: p.value, minOrderTenge: p.minOrderTenge),
                    const SizedBox(height: ZSpace.sm),
                    Align(alignment: Alignment.centerLeft, child: ZStatusBadge(key: const Key('pr-status'), kind: marketingStatusKind(status!), label: codeLabel(l, 'mcSt', status))),
                    const SizedBox(height: ZSpace.sm),
                    ZCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(l['prParams'], style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      for (final (label, value) in _facts(l, p)) _row(context, label, value),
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
