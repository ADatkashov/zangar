import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import '../booking_row.dart';
import 'calendar_model.dart';
import 'filters_sheet.dart';

/// All bookings the server returns: search, status chips and the master/service filter.
class BookingsTab extends StatefulWidget {
  const BookingsTab({super.key, required this.api, this.actions = const []});
  final BeautyApi api;
  final List<Widget> actions;

  @override
  State<BookingsTab> createState() => _BookingsTabState();
}

class _BookingsTabState extends State<BookingsTab> {
  String _query = '';
  BookingGroup _group = BookingGroup.all;
  BookingFilter _filter = const BookingFilter();

  Future<void> _filters() async {
    var masters = const <Specialist>[];
    var services = const <SalonService>[];
    try {
      masters = await widget.api.specialists();
      services = await widget.api.services();
    } on Object {
      // The sheet still offers the statuses.
    }
    if (!mounted) return;
    final chosen = await showFilters(context, current: _filter, masters: masters, services: services);
    if (chosen != null && mounted) setState(() => _filter = chosen);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['navRecords'],
      actions: [
        SoftIconButton(
          key: const Key('calendar-filters'),
          icon: Icons.tune,
          tooltip: s['filters'],
          badge: Badge(isLabelVisible: !_filter.isEmpty, child: const Icon(Icons.tune)),
          onPressed: _filters,
        ),
        ...widget.actions,
      ],
      body: BeautyLoad<AppointmentList>(
        load: widget.api.appointmentList,
        builder: (context, all, reload) {
          final found = searchBookings(all.items, _query, _group, _filter);
          return BeautyList(children: [
            TextField(
              key: const Key('history-search'),
              decoration: InputDecoration(hintText: s['searchHint'], prefixIcon: const Icon(Icons.search)),
              onChanged: (v) => setState(() => _query = v),
            ),
            BeautyPills(
              labels: [s['fAll'], s['fNew'], s['fActive'], s['fDone'], s['fCancelled']],
              selected: _group.index,
              onSelected: (i) => setState(() => _group = BookingGroup.values[i]),
            ),
            if (all.truncated) BeautyNote(s['truncated'], warning: true),
            if (found.isEmpty) SizedBox(height: 280, child: ZEmptyState(title: s['nothingFound'])),
            for (final v in found) BookingRow(api: widget.api, visit: v, reload: reload),
          ]);
        },
      ),
    );
  }
}
