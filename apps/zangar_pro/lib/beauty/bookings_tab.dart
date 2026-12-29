import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'kit.dart';
import 'strings.dart';
import 'v2.dart';
import 'visit_card.dart';
import 'workspaces.dart';

/// Filter chips of «Записи» and the statuses each keeps; an empty set keeps all.
const bookingFilters = <String, Set<String>>{
  'filterAll': {},
  'filterNew': {'assigned'},
  'filterActive': {'accepted', 'in_progress'},
  'filterDone': {'completed'},
  'filterNoShow': {'no_show'},
};

/// «Записи»: every visit of the specialist with search and status chips. It is also the history.
class BeautyBookingsTab extends StatefulWidget {
  const BeautyBookingsTab({super.key, required this.beauty});
  final BeautyWorkspace beauty;

  @override
  State<BeautyBookingsTab> createState() => _BeautyBookingsTabState();
}

class _BeautyBookingsTabState extends State<BeautyBookingsTab> {
  String _filter = 'filterAll';
  String _query = '';

  bool _matches(Appointment v) {
    final statuses = bookingFilters[_filter]!;
    if (statuses.isNotEmpty && !statuses.contains(v.status)) return false;
    if (_query.isEmpty) return true;
    final client = widget.beauty.api.clientOf(v.id)?.name ?? '';
    return '${v.number} ${v.fullTitle} $client'.toLowerCase().contains(_query);
  }

  @override
  Widget build(BuildContext context) => BeautyLoad<List<Appointment>>(
    load: widget.beauty.api.appointments,
    changes: widget.beauty.changes,
    builder: (context, all, _) => _body(context, all),
  );

  Widget _body(BuildContext context, List<Appointment> all) {
    final s = BeautyStrings.of(context);
    // What is still ahead comes first, soonest first; finished visits follow, latest first.
    final found = [
      for (final v in all)
        if (_matches(v)) v,
    ];
    final visits = [
      ...found.where((v) => !Appointment.closed.contains(v.status)),
      ...found.reversed.where((v) => Appointment.closed.contains(v.status)),
    ];
    return BeautyList(
      children: [
        _search(context, s),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [for (final key in bookingFilters.keys) _chip(context, key, s[key])]),
        ),
        if (visits.isEmpty) BeautyEmpty(s[all.isEmpty ? 'noVisitsYet' : 'nothingFound']),
        for (final v in visits) VisitCard(beauty: widget.beauty, visit: v),
      ],
    );
  }

  Widget _search(BuildContext context, BeautyStrings s) {
    final z = ZangarColors.of(context);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: z.outline),
    );
    return TextField(
      key: const Key('beauty-search'),
      onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
      decoration: InputDecoration(
        hintText: s['search'],
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: z.card,
        border: border,
        enabledBorder: border,
      ),
    );
  }

  Widget _chip(BuildContext context, String key, String label) {
    final z = ZangarColors.of(context);
    final on = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        key: Key(key),
        label: Text(label),
        selected: on,
        showCheckmark: false,
        selectedColor: z.primary,
        backgroundColor: z.card,
        labelStyle: TextStyle(fontSize: 12, color: on ? z.onPrimary : z.ink),
        shape: StadiumBorder(side: BorderSide(color: on ? z.primary : z.outline)),
        onSelected: (_) => setState(() => _filter = key),
      ),
    );
  }
}
