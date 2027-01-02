import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../marketing/promo_edit_api.dart';
import '../dispute_v31.dart' show v31Scope;
import '../localization/loc.dart';
import 'marketing_format.dart';
import 'phone/phone_fields.dart';
import 'phone/phone_parts.dart';
import 'promo_model.dart';
import 'promo_preview.dart';

/// Create (slot 086, ref-010) or edit of a promo code, hosted by a full-page route. The code is immutable after creation;
/// once a code was used the server freezes the discount definition, so those inputs are disabled.
class PromoForm extends StatefulWidget {
  const PromoForm({super.key, required this.api, this.promo});
  final PromoEditApi api;
  final PromoCard? promo;

  @override
  State<PromoForm> createState() => _PromoFormState();
}

class _PromoFormState extends State<PromoForm> {
  PromoCard? get _p => widget.promo;
  late final _code = TextEditingController(text: _p?.code);
  late final _value = TextEditingController(text: _p == null ? '' : '${_p!.value}');
  late final _min = TextEditingController(text: _p == null || _p!.minOrderTenge == 0 ? '' : '${_p!.minOrderTenge}');
  late final _max = TextEditingController(text: _p?.maxDiscountTenge?.toString());
  late final _total = TextEditingController(text: _p?.totalLimit?.toString());
  late final _perUser = TextEditingController(text: '${_p?.perUserLimit ?? 1}');
  late final _budget = TextEditingController(text: _p?.budgetTenge?.toString());
  late String _kind = _p?.kind ?? 'percent';
  late String _audience = _p?.audienceRule ?? 'any';
  late bool _stackable = _p?.stackable ?? false;
  late DateTime? _starts = _p?.startsAt.toLocal();
  late DateTime? _ends = _p?.endsAt.toLocal();
  bool _busy = false;
  String? _error;

  /// Only a new code asks who funds it.
  late final PromoPartnerSource? _source = _p == null && widget.api is PromoPartnerSource ? widget.api as PromoPartnerSource : null;
  List<({String id, String name})>? _partners;
  bool _partnersFailed = false;
  String? _partnerId;

  @override
  void initState() {
    super.initState();
    _loadPartners();
  }

  Future<void> _loadPartners() async {
    final source = _source;
    if (source == null) return;
    setState(() => _partnersFailed = false);
    try {
      final list = await source.fundingPartners();
      if (mounted) setState(() => _partners = list);
    } on Object {
      if (mounted) setState(() => _partnersFailed = true);
    }
  }

  bool get _locked => (_p?.used ?? 0) > 0;

  @override
  void dispose() {
    for (final c in [_code, _value, _min, _max, _total, _perUser, _budget]) {
      c.dispose();
    }
    super.dispose();
  }

  static int? _number(TextEditingController c) => int.tryParse(c.text.replaceAll(' ', ''));

  /// Empty is allowed (no limit); anything else must be a number of at least [min].
  static bool _optional(TextEditingController c, [int min = 1]) => c.text.trim().isEmpty || (_number(c) ?? -1) >= min;

  bool get _codeOk => _p != null || RegExp(r'^\S{3,32}$').hasMatch(_code.text.trim());

  bool get _valid {
    final v = _number(_value);
    final perUser = _number(_perUser);
    return _codeOk &&
        (_source == null || _partnerId != null) &&
        v != null &&
        v >= 1 &&
        (_kind != 'percent' || v <= 100) &&
        _starts != null &&
        _ends != null &&
        _ends!.isAfter(_starts!) &&
        _optional(_min, 0) &&
        _optional(_max) &&
        _optional(_budget) &&
        _optional(_total) &&
        perUser != null &&
        perUser >= 1 &&
        perUser <= 1000;
  }

  Future<void> _pick(bool start) async {
    final current = (start ? _starts : _ends) ?? DateTime.now();
    final day = await showDatePicker(context: context, initialDate: current, firstDate: DateTime(2024), lastDate: DateTime(2100));
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: start && _starts == null
          ? const TimeOfDay(hour: 0, minute: 0)
          : !start && _ends == null
          ? const TimeOfDay(hour: 23, minute: 59)
          : TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;
    final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    setState(() => start ? _starts = at : _ends = at);
  }

  Widget _partnerField(Loc l) {
    final field = DropdownButtonFormField<String>(
      key: const Key('pr-f-partner'),
      isExpanded: true,
      initialValue: _partnerId,
      style: _phone ? phoneValueStyle(context) : null,
      decoration: _phone ? const InputDecoration(contentPadding: phoneFieldPadding) : InputDecoration(labelText: l['prPartner'], isDense: true),
      items: [
        for (final p in _partners ?? const <({String id, String name})>[])
          DropdownMenuItem(
            value: p.id,
            child: Text(p.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => setState(() => _partnerId = v),
    );
    return _phone ? PhoneLabeled(l['prPartner'], child: field) : field;
  }

  Future<void> _save() async {
    final l = Loc.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    // An untouched instant is sent exactly as stored: the server compares the frozen start to the microsecond.
    DateTime instant(DateTime local, DateTime? stored) => stored != null && stored.toLocal() == local ? stored : local;
    final edit = PromoEdit(
      kind: _kind,
      value: _number(_value)!,
      startsAt: instant(_starts!, _p?.startsAt),
      endsAt: instant(_ends!, _p?.endsAt),
      audienceRule: _audience,
      serviceCode: _p?.serviceCode,
      minOrderTenge: _number(_min),
      maxDiscountTenge: _number(_max),
      totalLimit: _number(_total),
      perUserLimit: _number(_perUser),
      budgetTenge: _number(_budget),
      stackable: _stackable,
    );
    try {
      if (_source != null) {
        await _source.createFor(_partnerId!, _code.text.trim().toUpperCase(), edit);
      } else if (_p == null) {
        await widget.api.create(_code.text.trim().toUpperCase(), edit);
      } else {
        await widget.api.update(_p!.id, edit);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = promoFailureText(l, e);
        });
      }
    }
  }

  bool get _phone => marketingPhone(context);

  Widget _field(String key, TextEditingController c, String label, {bool enabled = true, String? suffix, bool number = true, int? limit}) => Padding(
    padding: EdgeInsets.only(bottom: _phone ? 8 : ZSpace.sm),
    child: _phone
        ? ZV31Input(
            fieldKey: Key(key),
            label: suffix == null ? label : '$label, $suffix',
            controller: c,
            enabled: enabled,
            inputFormatters: [if (limit != null) LengthLimitingTextInputFormatter(limit)],
            keyboardType: number ? TextInputType.number : TextInputType.text,
            onChanged: (_) => setState(() {}),
          )
        : TextField(
            key: Key(key),
            controller: c,
            enabled: enabled,
            inputFormatters: [if (limit != null) LengthLimitingTextInputFormatter(limit)],
            keyboardType: number ? TextInputType.number : TextInputType.text,
            textCapitalization: number ? TextCapitalization.none : TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: label, suffixText: suffix, isDense: true),
          ),
  );

  Widget _date(String key, String label, DateTime? value, VoidCallback? onTap) => Padding(
    padding: EdgeInsets.only(bottom: _phone ? 8 : ZSpace.sm),
    child: _phone
        ? PhonePickField(fieldKey: Key(key), label: label, value: value == null ? '—' : dateTime(value), onTap: onTap)
        : OutlinedButton.icon(
            key: Key(key),
            onPressed: onTap,
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text('$label: ${value == null ? '—' : dateTime(value)}'),
          ),
  );

  Widget _choice(String key, String label, bool selected, VoidCallback? onTap) => _phone
      ? ZV31Chip(key: Key(key), label: label, selected: selected, onTap: onTap)
      : ChoiceChip(key: Key(key), label: Text(label), selected: selected, onSelected: onTap == null ? null : (_) => onTap());

  Widget _actions(Loc l) {
    final cancel = _busy ? null : () => Navigator.of(context).maybePop(false);
    final save = _valid && !_busy ? _save : null;
    if (_phone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          PhoneButton(l['save'], buttonKey: const Key('pr-save'), onPressed: save),
          PhoneButton(l['cancel'], buttonKey: const Key('pr-cancel'), primary: false, onPressed: cancel),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(key: const Key('pr-cancel'), onPressed: cancel, child: Text(l['cancel'])),
        ),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: FilledButton(key: const Key('pr-save'), onPressed: save, child: Text(l['save'])),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => _phone ? v31Scope(_form) : _form(context);

  Widget _form(BuildContext context) {
    final l = Loc.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final preview = PromoPreview(code: _code.text.trim().toUpperCase(), kind: _kind, value: _number(_value), minOrderTenge: _number(_min) ?? 0);
    final fields = <Widget>[
      if (_locked)
        Padding(
          padding: const EdgeInsets.only(bottom: ZSpace.sm),
          child: Text(
            l['prLockedNote'],
            key: const Key('pr-locked'),
            style: t.bodySmall?.copyWith(color: z.muted),
          ),
        ),
      _field('pr-f-code', _code, l['mcPromoCode'], enabled: _p == null, number: false, limit: 32),
      if (_partnersFailed)
        TextButton.icon(key: const Key('pr-partners-retry'), onPressed: _loadPartners, icon: const Icon(Icons.refresh), label: Text(l['prPartnersFailed']))
      else if (_source != null)
        Padding(
          padding: const EdgeInsets.only(bottom: ZSpace.sm),
          child: _partnerField(l),
        ),
      Wrap(
        spacing: ZSpace.xs,
        runSpacing: ZSpace.xs,
        children: [
          for (final (k, label) in [('percent', l['prPercent']), ('fixed', l['prFixed'])])
            _choice('pr-kind-$k', label, _kind == k, _locked ? null : () => setState(() => _kind = k)),
        ],
      ),
      const SizedBox(height: ZSpace.sm),
      _field('pr-f-value', _value, l['prValue'], enabled: !_locked, suffix: _kind == 'percent' ? '%' : '₸'),
      _field('pr-f-min', _min, l['mcPromoMinOrder'], enabled: !_locked, suffix: '₸'),
      _field('pr-f-max', _max, l['prMaxDiscount'], suffix: '₸'),
      _field('pr-f-total', _total, l['prTotalLimit']),
      _field('pr-f-peruser', _perUser, l['prPerUser']),
      _field('pr-f-budget', _budget, l['mcPromoBudget'], suffix: '₸'),
      _date('pr-f-starts', l['prStarts'], _starts, _locked ? null : () => _pick(true)),
      _date('pr-f-ends', l['prEnds'], _ends, () => _pick(false)),
      Text(l['prAudience'], style: t.bodySmall?.copyWith(color: z.muted)),
      Wrap(
        spacing: ZSpace.xs,
        runSpacing: ZSpace.xs,
        children: [
          for (final a in const ['any', 'first_order', 'repeat_order'])
            _choice('pr-aud-$a', codeLabel(l, 'prAud', a), _audience == a, _locked ? null : () => setState(() => _audience = a)),
        ],
      ),
      SwitchListTile(
        key: const Key('pr-stackable'),
        contentPadding: EdgeInsets.zero,
        title: Text(l['prStackable']),
        value: _stackable,
        onChanged: _locked ? null : (v) => setState(() => _stackable = v),
      ),
      Text(l['prNoNameNote'], style: t.bodySmall?.copyWith(color: z.muted)),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        // ref-010: fields on the left, live preview on the right; stacked on a phone.
        final wide = box.maxWidth >= 700;
        return ListView(
          key: const Key('pr-form'),
          padding: _phone ? phoneBodyPadding : const EdgeInsets.all(ZSpace.md),
          children: [
            if (!_phone) ...[
              Text(_p == null ? l['prCreate'] : l['prEdit'], style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: ZSpace.sm),
            ],
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: fields),
                  ),
                  const SizedBox(width: ZSpace.md),
                  Expanded(flex: 2, child: preview),
                ],
              )
            else ...[
              if (!_phone) ...[preview, const SizedBox(height: ZSpace.md)],
              ...fields,
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: ZSpace.sm),
                child: Text(
                  _error!,
                  key: const Key('pr-f-error'),
                  style: TextStyle(color: z.danger),
                ),
              ),
            const SizedBox(height: ZSpace.md),
            _actions(l),
          ],
        );
      },
    );
  }
}
