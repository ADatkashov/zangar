import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';

/// A new promo code. The server checks it again; pops true once it is created.
class PromoForm extends StatefulWidget {
  const PromoForm({super.key, required this.api});
  final BeautyApi api;

  @override
  State<PromoForm> createState() => _PromoFormState();
}

class _PromoFormState extends State<PromoForm> {
  final _fields = {
    for (final k in ['code', 'value', 'minOrder', 'maxDiscount', 'totalLimit', 'perUser', 'budget']) k: TextEditingController()
  };
  String _kind = 'fixed';
  String _audience = 'any';
  late DateTime _from = DateUtils.dateOnly(CityTime.now());
  late DateTime _to = DateUtils.addDaysToDate(_from, 30);
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _text(String key) => _fields[key]!.text.trim();
  int? _number(String key) => int.tryParse(_text(key));

  bool get _valid => _text('code').length >= 3 && (_number('value') ?? 0) > 0 && !_to.isBefore(_from);

  Future<void> _pick(bool start) async {
    final today = DateUtils.dateOnly(CityTime.now());
    final current = start ? _from : _to;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(today) ? today : current,
      firstDate: today,
      lastDate: DateUtils.addDaysToDate(today, 365),
    );
    if (picked == null || !mounted) return;
    setState(() => start ? _from = picked : _to = picked);
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final done = await beautyRun(
      context,
      () => widget.api.createPromoCode(PromoCodeDraft(
        code: _text('code'),
        kind: _kind,
        value: _number('value')!,
        audience: _audience,
        startsAt: _from,
        endsAt: DateUtils.addDaysToDate(_to, 1),
        minOrder: _number('minOrder'),
        maxDiscount: _kind == 'percent' ? _number('maxDiscount') : null,
        totalLimit: _number('totalLimit'),
        perUserLimit: _number('perUser'),
        budget: _number('budget'),
      )),
    );
    if (!mounted) return;
    if (done) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    Widget field(String key, String label, {bool number = true, bool optional = false, int maxLength = 9, String? helper}) => TextField(
          key: Key('promo-$key'),
          controller: _fields[key],
          keyboardType: number ? TextInputType.number : TextInputType.text,
          textCapitalization: number ? TextCapitalization.none : TextCapitalization.characters,
          maxLength: maxLength,
          decoration: InputDecoration(labelText: optional ? '${s[label]} (${s['promoOptional']})' : s[label], helperText: helper, counterText: ''),
          onChanged: (_) => setState(() {}),
        );
    Widget choices(Map<String, String> options, String selected, ValueChanged<String> set) => Wrap(spacing: ZSpace.sm, children: [
          for (final MapEntry(:key, :value) in options.entries)
            ChoiceChip(key: Key('promo-$key'), label: Text(s[value]), showCheckmark: false, selected: selected == key, onSelected: (_) => setState(() => set(key))),
        ]);
    Widget date(String label, DateTime value, bool start) => OutlinedButton(
          key: Key(start ? 'promo-from' : 'promo-to'),
          onPressed: () => _pick(start),
          child: Text('${s[label]}: ${day(context, value)}'),
        );
    return BeautyPage(
      title: s['promoNew'],
      bottom: FilledButton(key: const Key('promo-save'), onPressed: _busy || !_valid ? null : _save, child: Text(s['promoCreate'])),
      body: BeautyList(children: [
        field('code', 'promoCode', number: false, maxLength: 32, helper: s['promoCodeHint']),
        choices(const {'fixed': 'promoFixed', 'percent': 'promoPercent'}, _kind, (v) => _kind = v),
        field('value', 'promoValue'),
        if (_kind == 'percent') field('maxDiscount', 'promoMaxDiscount', optional: true),
        choices(const {'any': 'promoAny', 'first_order': 'promoFirst', 'repeat_order': 'promoRepeat'}, _audience, (v) => _audience = v),
        date('promoStarts', _from, true),
        date('promoEnds', _to, false),
        field('minOrder', 'promoMinOrder', optional: true),
        field('totalLimit', 'promoTotalLimit', optional: true),
        field('perUser', 'promoPerUser', optional: true),
        field('budget', 'promoBudget', optional: true),
        BizNote(s['promoFundedNote']),
      ]),
    );
  }
}
