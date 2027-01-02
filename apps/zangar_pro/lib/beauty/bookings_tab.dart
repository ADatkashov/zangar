import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart' show formatDay;
import 'kit.dart';
import 'strings.dart';
import 'v2_theme.dart';
import 'visit_row.dart';
import 'workspaces.dart';

/// Filter chips of «Записи» and the statuses each keeps; an empty set keeps all.
const bookingFilters = <String, Set<String>>{
  'filterAll': {},
  'filterNew': {'assigned'},
  'filterActive': {'accepted', 'in_progress'},
  'filterDone': {'completed'},
  'filterNoShow': {'no_show'},
};

/// «Записи» (frame 127:204229): every visit of the specialist with search and status chips. It is also the history.
class BeautyBookingsTab extends StatefulWidget {
  const BeautyBookingsTab({super.key, required this.beauty});
  final BeautyWorkspace beauty;

  @override
  State<BeautyBookingsTab> createState() => _BeautyBookingsTabState();
}

class _BeautyBookingsTabState extends State<BeautyBookingsTab> {
  final _search = TextEditingController();
  String _filter = 'filterAll';
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(Appointment v) {
    final statuses = bookingFilters[_filter]!;
    if (statuses.isNotEmpty && !statuses.contains(v.status)) return false;
    if (_query.isEmpty) return true;
    final client = widget.beauty.api.clientOf(v.id)?.name ?? '';
    return '${v.number} ${v.fullTitle} $client'.toLowerCase().contains(_query);
  }

  @override
  Widget build(BuildContext context) => BeautyV31Theme(
    child: BeautyLoad<List<Appointment>>(
      load: widget.beauty.api.appointments,
      changes: widget.beauty.changes,
      builder: (context, all, _) => _body(context, all),
    ),
  );

  Widget _body(BuildContext context, List<Appointment> all) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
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
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        // The field has no filter button, so its empty end keeps no room and the hint is read in full.
        Theme(
          data: Theme.of(context).copyWith(
            inputDecorationTheme: Theme.of(context).inputDecorationTheme
                .copyWith(suffixIconConstraints: const BoxConstraints()),
          ),
          child: ZV31Search(
            key: const Key('beauty-search'),
            controller: _search,
            hint: s['search'],
            clearLabel: s['clearSearch'],
            onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final key in bookingFilters.keys)
              ZV31Chip(
                key: Key(key),
                label: s[key],
                selected: _filter == key,
                onTap: () => setState(() => _filter = key),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (visits.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              s[all.isEmpty ? 'noVisitsYet' : 'nothingFound'],
              textAlign: TextAlign.center,
              style: ZV31Text.body.copyWith(color: z.inkMuted),
            ),
          ),
        for (final v in visits) ...[
          VisitRow(
            key: Key('visit-${v.id}'),
            beauty: widget.beauty,
            visit: v,
            subtitle: '${_day(s, v.start)} · ${visitRowStatus(s, v.status)}',
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  /// «Сегодня», «Вчера», «Завтра» or «5 янв».
  String _day(BeautyStrings s, DateTime start) {
    final now = CityTime.now();
    for (final (shift, key) in const [(0, 'today'), (-1, 'dayYesterday'), (1, 'dayTomorrow')]) {
      if (dateOf(start) == DateTime(now.year, now.month, now.day + shift)) return s[key];
    }
    return formatDay(s.lang, start);
  }
}
