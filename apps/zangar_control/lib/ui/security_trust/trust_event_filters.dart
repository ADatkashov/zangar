import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../security_trust/trust_models.dart';
import '../admins/admin_parts.dart';
import '../section_layout.dart';
import 'trust_strings.dart';

const _sorts = {
  'sOldest': ('occurredAt', 'asc'),
  'sSevDesc': ('severity', 'desc'),
  'sSevAsc': ('severity', 'asc'),
};

/// The filter form of the event list; on a phone it folds behind one button.
class EventFilters extends StatefulWidget {
  const EventFilters({super.key, required this.cities, required this.onApply});

  /// City id to name.
  final Map<String, String> cities;
  final ValueChanged<EventFilter> onApply;

  @override
  State<EventFilters> createState() => _EventFiltersState();
}

class _EventFiltersState extends State<EventFilters> {
  final _actor = TextEditingController();
  final _resourceType = TextEditingController();
  final _resourceId = TextEditingController();
  String? _type, _severity, _result, _city, _sort;
  DateTime? _from, _to;
  bool _open = false;
  int _cleared = 0;

  @override
  void dispose() {
    _actor.dispose();
    _resourceType.dispose();
    _resourceId.dispose();
    super.dispose();
  }

  void _apply() {
    final sort = _sorts[_sort] ?? ('occurredAt', 'desc');
    setState(() => _open = false);
    widget.onApply(
      EventFilter(
        type: _type,
        severity: _severity,
        result: _result,
        cityId: _city,
        actor: _actor.text.trim(),
        resourceType: _resourceType.text.trim(),
        resourceId: _resourceId.text.trim(),
        from: _from,
        // The chosen last day is included: the server's `to` is exclusive.
        to: _to == null ? null : DateTime(_to!.year, _to!.month, _to!.day + 1),
        sort: sort.$1,
        order: sort.$2,
      ),
    );
  }

  void _reset() {
    _actor.clear();
    _resourceType.clear();
    _resourceId.clear();
    setState(() {
      _type = _severity = _result = _city = _sort = null;
      _from = _to = null;
      _cleared++;
    });
    _apply();
  }

  Future<void> _pick(bool from) async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: (from ? _from : _to) ?? now,
      firstDate: DateTime(2026),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (day == null || !mounted) return;
    setState(() => from ? _from = day : _to = day);
  }

  double get _fieldWidth {
    if (!isCompactWidth(context)) return 220;
    // Two fields a row on a phone.
    return (MediaQuery.sizeOf(context).width - ZSpace.md * 2 - ZSpace.sm) / 2;
  }

  Widget _drop(String id, String label, String? value, Map<String, String> values, ValueChanged<String?> set, {String? all, double? width}) =>
      FilterDrop(
        key: Key('trust-filter-$id-$_cleared'),
        label: label,
        allLabel: all ?? TrustStrings.of(context)['all'],
        value: value,
        width: width ?? _fieldWidth,
        values: values,
        onChanged: (v) => setState(() => set(v)),
      );

  Widget _text(String id, TextEditingController c, String label) => SizedBox(
    width: _fieldWidth,
    child: TextField(
      key: Key('trust-filter-$id'),
      controller: c,
      maxLength: 120,
      decoration: InputDecoration(labelText: label, isDense: true, counterText: ''),
      onSubmitted: (_) => _apply(),
    ),
  );

  Widget _date(bool from, DateTime? value) {
    final s = TrustStrings.of(context);
    final text = value == null ? '—' : MaterialLocalizations.of(context).formatShortDate(value);
    return OutlinedButton.icon(
      key: Key(from ? 'trust-filter-from' : 'trust-filter-to'),
      style: inlineButton,
      onPressed: () => _pick(from),
      icon: const Icon(Icons.calendar_today_outlined, size: 18),
      label: Text('${s[from ? 'from' : 'to']}: $text'),
    );
  }

  List<Widget> _actions(TrustStrings s) => [
    FilledButton(key: const Key('trust-apply'), style: inlineButton, onPressed: _apply, child: Text(s['apply'])),
    TextButton(key: const Key('trust-reset'), onPressed: _reset, child: Text(s['reset'])),
  ];

  Widget _form(TrustStrings s, {required bool actions}) => Wrap(
    spacing: ZSpace.sm,
    runSpacing: ZSpace.sm,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      _drop('type', s['type'], _type, s.options(trustEventTypes), (v) => _type = v),
      _drop('severity', s['severity'], _severity, s.options(trustSeverities), (v) => _severity = v),
      _drop('result', s['result'], _result, s.options(trustResults), (v) => _result = v),
      if (widget.cities.isNotEmpty) _drop('city', s['city'], _city, widget.cities, (v) => _city = v),
      _text('actor', _actor, s['actor']),
      _text('resource-type', _resourceType, s['resourceType']),
      _text('resource-id', _resourceId, s['resourceId']),
      _drop('sort', s['sort'], _sort, s.options(_sorts.keys), (v) => _sort = v, all: s['sNewest'], width: isCompactWidth(context) ? _fieldWidth * 2 + ZSpace.sm : null),
      _date(true, _from),
      _date(false, _to),
      if (actions) Row(mainAxisSize: MainAxisSize.min, spacing: ZSpace.sm, children: _actions(s)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    const padding = EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0);
    if (!isCompactWidth(context)) return Padding(padding: padding, child: _form(s, actions: true));
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OutlinedButton.icon(
            key: const Key('trust-filters-toggle'),
            style: inlineButton,
            onPressed: () => setState(() => _open = !_open),
            icon: Icon(_open ? Icons.expand_less : Icons.tune),
            label: Text(s['filters']),
          ),
          // Offstage keeps the typed values while the form is folded.
          Offstage(
            offstage: !_open,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.34),
                  child: SingleChildScrollView(padding: const EdgeInsets.only(top: ZSpace.sm), child: _form(s, actions: false)),
                ),
                // Outside the scroll area: always reachable.
                Wrap(spacing: ZSpace.sm, children: _actions(s)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
