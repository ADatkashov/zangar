import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import '../booking_row.dart';
import 'calendar_model.dart';
import 'filters_sheet.dart';

/// All bookings the server returns: search, group chips and the status, specialist and service filter.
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

  Widget _search(BuildContext context, BeautyStrings s) {
    final z = ZV31.of(context);
    OutlineInputBorder border([Color? color]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(z.radiusControl),
          borderSide: color == null ? BorderSide.none : BorderSide(color: color, width: 2),
        );
    return TextField(
      key: const Key('history-search'),
      textInputAction: TextInputAction.search,
      onChanged: (v) => setState(() => _query = v),
      decoration: InputDecoration(
        hintText: s['searchHint'],
        fillColor: z.surfaceAlt,
        border: border(),
        enabledBorder: border(),
        focusedBorder: border(z.primary),
        prefixIcon: Center(widthFactor: 1, child: ZV31Icon(ZV31Glyph.search, size: 22, color: z.ink)),
        prefixIconConstraints: const BoxConstraints(minWidth: 50, minHeight: 56),
        suffixIcon: IconButton(
          key: const Key('calendar-filters'),
          tooltip: s['filters'],
          onPressed: _filters,
          icon: Badge(
            isLabelVisible: !_filter.isEmpty,
            smallSize: 8,
            backgroundColor: z.accent,
            child: ZV31Icon(ZV31Glyph.filter, size: 22, color: z.primary),
          ),
        ),
      ),
    );
  }

  /// Rows under their day, in the order of [found].
  List<Widget> _byDay(BuildContext context, BeautyStrings s, List<Appointment> found, Future<void> Function() reload) {
    final z = ZV31.of(context);
    final material = MaterialLocalizations.of(context);
    final groups = <(DateTime, List<Appointment>)>[];
    for (final v in found) {
      final date = DateUtils.dateOnly(v.start);
      if (groups.isEmpty || groups.last.$1 != date) groups.add((date, []));
      groups.last.$2.add(v);
    }
    return [
      for (final (date, visits) in groups) ...[
        Text(
          DateUtils.isSameDay(date, CityTime.now())
              ? '${s['today']}, ${material.formatShortMonthDay(date)}'
              : capitalized(material.formatMediumDate(date)),
          style: ZV31Text.captionStrong.copyWith(color: z.inkMuted),
        ),
        SalonDivided([for (final v in visits) BookingRow(api: widget.api, visit: v, reload: reload)]),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['navRecords'],
      actions: widget.actions,
      body: BeautyLoad<AppointmentList>(
        load: widget.api.appointmentList,
        builder: (context, all, reload) {
          final found = searchBookings(all.items, _query, _group, _filter);
          return BeautyList(children: [
            _search(context, s),
            SalonChips(
              labels: [s['fAll'], s['fWaiting'], s['fActive'], s['fClosed']],
              selected: {_group.index},
              onSelected: (i) => setState(() => _group = BookingGroup.values[i]),
            ),
            if (all.truncated) BizNote(s['truncated'], warning: true),
            if (found.isEmpty) SizedBox(height: 280, child: ZEmptyState(title: s['nothingFound'])),
            ..._byDay(context, s, found, reload),
          ]);
        },
      ),
    );
  }
}
