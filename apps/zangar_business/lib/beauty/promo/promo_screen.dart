import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import 'promo_form.dart';

/// The salon's own promo codes: what each gives, how much it was used, and switching one off.
class PromoScreen extends StatefulWidget {
  const PromoScreen({super.key, required this.api});
  final BeautyApi api;

  @override
  State<PromoScreen> createState() => _PromoScreenState();
}

class _PromoScreenState extends State<PromoScreen> {
  int _revision = 0;

  Future<void> _create() async {
    final created = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(builder: (_) => PromoForm(api: widget.api)));
    if (created == true && mounted) setState(() => _revision++);
  }

  Future<void> _stop(PromoCode code) async {
    final s = BeautyStrings.of(context);
    final yes = await beautyConfirm(context, title: '${s['promoStop']} ${code.code}', body: s['promoStopAsk'], action: s['promoStop']);
    if (!yes || !mounted) return;
    final done = await beautyRun(context, () => widget.api.deactivatePromoCode(code.id));
    if (done && mounted) setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['promos'],
      body: BeautyLoad<PromoCodeList>(
        key: ValueKey(_revision),
        load: widget.api.promoCodes,
        builder: (context, data, _) => BeautyList(children: [
          if (data.enabled)
            FilledButton.icon(key: const Key('add-promo'), onPressed: _create, icon: const Icon(Icons.add), label: Text(s['promoNew']))
          else
            BizNote(s['promoOff'], warning: true, icon: Icons.warning_amber),
          if (data.items.isEmpty) SizedBox(height: 360, child: ZEmptyState(title: s['promoNone'])),
          for (final code in data.items) _PromoCard(code: code, onStop: () => _stop(code)),
          BizNote(s['promoFundedNote']),
        ]),
      ),
    );
  }
}

class _PromoCard extends StatelessWidget {
  const _PromoCard({required this.code, required this.onStop});
  final PromoCode code;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    final ended = !code.endsAt.isAfter(CityTime.now());
    final state = !code.active ? 'promoStopped' : (ended ? 'promoEnded' : 'promoActive');
    final discount = code.kind == 'percent' ? '−${code.value}%' : '−${money(code.value)}';
    final audience = switch (code.audience) { 'first_order' => 'promoFirst', 'repeat_order' => 'promoRepeat', _ => 'promoAny' };
    final lastDay = day(context, code.endsAt.subtract(const Duration(minutes: 1)));
    final uses = code.totalLimit == null ? '${code.uses}' : '${code.uses}/${code.totalLimit}';
    return BizCard(
      child: Column(key: Key('promo-${code.code}'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('${code.code} · $discount', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
          BizChip(s[state], statusColors(context, state == 'promoActive' ? 'succeeded' : 'cancelled')),
        ]),
        const SizedBox(height: ZSpace.sm),
        Text('${s[audience]} · ${s['promoUntil'].replaceAll('{d}', lastDay)}', style: t.bodyMedium),
        Text('${s['promoUses'].replaceAll('{n}', uses)} · ${s['promoGiven'].replaceAll('{s}', money(code.discounted))}', style: t.bodySmall),
        if (code.active && !ended)
          Align(alignment: Alignment.centerRight, child: TextButton(key: Key('stop-${code.code}'), onPressed: onStop, child: Text(s['promoStop']))),
      ]),
    );
  }
}
