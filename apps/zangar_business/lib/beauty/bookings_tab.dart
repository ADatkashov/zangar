import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_row.dart';

/// All salon bookings grouped by day. The backend has no date range filter, so there is no calendar grid.
class BookingsTab extends StatefulWidget {
  const BookingsTab({super.key, required this.api});
  final BeautyApi api;

  @override
  State<BookingsTab> createState() => _BookingsTabState();
}

class _BookingsTabState extends State<BookingsTab> {
  int _filter = 0;

  bool _matches(Appointment v) => switch (_filter) {
        1 => v.status == 'pending',
        2 => !Appointment.closed.contains(v.status) && v.status != 'pending',
        3 => Appointment.closed.contains(v.status),
        _ => true,
      };

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['navBookings'],
      pills: BeautyPills(
        labels: [s['fAll'], s['fWaiting'], s['fActive'], s['fClosed']],
        selected: _filter,
        onSelected: (i) => setState(() => _filter = i),
      ),
      body: BeautyLoad<List<Appointment>>(
        load: widget.api.appointments,
        builder: (context, all, reload) {
          final today = DateUtils.dateOnly(CityTime.now());
          // Today and later in time order, then the past, newest first.
          final visits = all.where(_matches).toList();
          final next = visits.where((v) => !v.start.isBefore(today)).toList()..sort((a, b) => a.start.compareTo(b.start));
          final past = visits.where((v) => v.start.isBefore(today)).toList()..sort((a, b) => b.start.compareTo(a.start));
          if (visits.isEmpty) {
            return BeautyList(children: [SizedBox(height: 360, child: ZEmptyState(title: s['noBookings']))]);
          }
          final rows = <Widget>[];
          DateTime? last;
          for (final v in [...next, ...past]) {
            final date = DateUtils.dateOnly(v.start);
            if (date != last) {
              last = date;
              rows.add(Text(day(context, date), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)));
            }
            rows.add(BookingRow(api: widget.api, visit: v, reload: reload));
          }
          return BeautyList(children: rows);
        },
      ),
    );
  }
}
