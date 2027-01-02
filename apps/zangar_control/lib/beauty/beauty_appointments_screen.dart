import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/people_table.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_appointment_screen.dart';
import 'beauty_kit.dart';
import 'beauty_labels.dart';
import 'beauty_pager.dart';
import 'beauty_theme.dart';

/// Appointment registry (`GET /control/appointments`), V3.1 127:248080: status and visit date filters, server pages.
/// The registry never carries client identity; the API has no specialist filter, number search or export.
class BeautyAppointmentsScreen extends StatefulWidget {
  const BeautyAppointmentsScreen({super.key, required this.api, this.salonId});
  final BeautyControlApi api;

  /// Set when opened from a salon: only its appointments, without the note.
  final String? salonId;

  @override
  State<BeautyAppointmentsScreen> createState() => _BeautyAppointmentsScreenState();
}

class _BeautyAppointmentsScreenState extends State<BeautyAppointmentsScreen> {
  static const _pageSize = 20;
  String _status = 'all';
  DateTimeRange? _range;
  int _page = 0;

  Future<void> _pickRange() async {
    final now = CityTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _range,
    );
    if (picked != null && mounted) _filterDates(picked);
  }

  void _filterDates(DateTimeRange? range) => setState(() {
        _range = range;
        _page = 0;
      });

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _content);

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    final range = _range;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: _filters(context),
        ),
        Expanded(
          child: BeautyLoad<BeautyPageOf<ControlAppointment>>(
            version: (_status, _range, _page),
            load: () => widget.api.appointments(
              salonId: widget.salonId,
              status: _status == 'all' ? null : _status,
              from: range?.start,
              to: range?.end,
              page: _page,
              size: _pageSize,
            ),
            builder: (context, data, _) => data.total == 0
                ? ZStateView(key: const Key('beauty-empty'), icon: Icons.inbox_outlined, title: s['beautyAppointmentsEmpty'])
                : ListView(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                    children: [
                      _table(context, data.items),
                      BeautyPager(data: data, page: _page, pageSize: _pageSize, onPage: (v) => setState(() => _page = v)),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _filters(BuildContext context) {
    final s = Strings.of(context);
    final range = _range;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        PFilterChip(
          key: const Key('beauty-status'),
          label: s['beautyState'],
          value: _status,
          neutral: 'all',
          options: {
            'all': s['filterAll'],
            for (final v in BeautyStatusPill.values) v: beautyStatusLabel(s, v),
          },
          onSelected: (v) => setState(() {
            _status = v;
            _page = 0;
          }),
        ),
        OutlinedButton.icon(
          key: const Key('beauty-date-filter'),
          // The same 36 px chip as the status filter; the tap target stays 48 px.
          style: outlineButton(context).copyWith(
            minimumSize: const WidgetStatePropertyAll(Size(48, 36)),
            padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
            textStyle: const WidgetStatePropertyAll(ZV31Text.label),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(ZV31.of(context).radiusChip)),
            ),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          onPressed: _pickRange,
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          label: Text(range == null ? s['beautyAnyDate'] : '${_day(range.start)} – ${_day(range.end)}'),
        ),
        if (range != null)
          IconButton(
            key: const Key('beauty-date-clear'),
            tooltip: s['beautyAnyDate'],
            onPressed: () => _filterDates(null),
            icon: const Icon(Icons.close),
          ),
        if (widget.salonId == null)
          Text(s['beautyRegistryNote'], style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
      ],
    );
  }

  Widget _table(BuildContext context, List<ControlAppointment> items) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return PTable(
      minWidth: 900,
      columns: [
        pFixed(s['beautyNumber'], 120),
        pFlex(s['beautySalonMaster'], 3),
        pFlex(s['beautyServices'], 2),
        pFixed(s['beautyVisit'], 120),
        pFixed(s['beautyAmount'], 120),
        pFlex(s['beautyPayment'], 2),
        pFixed(s['beautyState'], 170),
      ],
      rows: [
        for (final a in items)
          () {
            final master = a.visit.specialistName ?? s['beautyAnyMaster'];
            final tag = appointmentTag(s, a.visit.status);
            return (
              key: Key('beauty-appointment-${a.visit.id}'),
              onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
                    builder: (_) => BeautyTheme(child: BeautyAppointmentScreen(api: widget.api, id: a.visit.id)),
                  )),
              selected: false,
              cells: <Widget>[
                Text(a.visit.number),
                PTitleCell(title: Text(a.salonName), caption: master),
                Text(a.visit.fullTitle),
                Text(visitTime(a.visit.start)),
                Text(priceOf(s, a.visit)),
                Text(paymentLabel(s, a.visit)),
                tag,
              ],
              narrow: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${a.visit.number} · ${a.salonName}', style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                  Text('$master · ${a.visit.fullTitle}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                  Text(
                    '${visitTime(a.visit.start)} · ${priceOf(s, a.visit)} · ${paymentLabel(s, a.visit)}',
                    style: ZV31Text.caption.copyWith(color: z.inkMuted),
                  ),
                  const SizedBox(height: 6),
                  tag,
                ],
              ),
            );
          }(),
      ],
    );
  }

  static String _day(DateTime d) => '${'${d.day}'.padLeft(2, '0')}.${'${d.month}'.padLeft(2, '0')}';
}
