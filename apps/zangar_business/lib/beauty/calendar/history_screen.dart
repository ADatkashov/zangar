import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import '../booking_row.dart';
import 'calendar_model.dart';

/// Past and closed bookings, and a search over everything the server returned.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.api});
  final BeautyApi api;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['history'],
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, 12, ZSpace.md, 0),
          child: TextField(
            key: const Key('history-search'),
            decoration: InputDecoration(hintText: s['searchHint'], prefixIcon: const Icon(Icons.search)),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(
          child: BeautyLoad<AppointmentList>(
            load: widget.api.appointmentList,
            builder: (context, all, reload) {
              final found = searchBookings(all.items, _query, CityTime.now());
              return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
                if (all.truncated) ...[BeautyNote(s['truncated'], warning: true), const SizedBox(height: 10)],
                if (found.isEmpty) SizedBox(height: 280, child: ZEmptyState(title: s['nothingFound'])),
                for (final v in found)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: BookingRow(api: widget.api, visit: v, reload: reload, showDate: true),
                  ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}
