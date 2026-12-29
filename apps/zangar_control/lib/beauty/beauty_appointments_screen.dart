import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/amount_format.dart';
import '../ui/strings.dart';
import 'beauty_appointment_screen.dart';
import 'beauty_kit.dart';
import 'beauty_theme.dart';

/// Appointment registry (`GET /control/appointments`): status and visit date filters, server pages. The registry never
/// carries client identity; number search and export are not offered by the API.
class BeautyAppointmentsScreen extends StatefulWidget {
  const BeautyAppointmentsScreen({super.key, required this.api, this.salonId});
  final BeautyControlApi api;

  /// Set when opened from a salon: only its appointments, without the page header.
  final String? salonId;

  @override
  State<BeautyAppointmentsScreen> createState() => _BeautyAppointmentsScreenState();
}

class _BeautyAppointmentsScreenState extends State<BeautyAppointmentsScreen> {
  String? _status;
  DateTimeRange? _range;

  Future<void> _pickRange() async {
    final now = CityTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _range,
    );
    if (picked != null && mounted) setState(() => _range = picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    const flex = [2, 3, 3, 2, 2, 2, 2];
    final range = _range;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
          child: Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final v in [null, ...BeautyStatusPill.values])
                ChoiceChip(
                  key: Key('beauty-status-${v ?? 'all'}'),
                  label: Text(v == null ? s['filterAll'] : beautyStatusLabel(s, v)),
                  selected: _status == v,
                  onSelected: (_) => setState(() => _status = v),
                ),
              OutlinedButton.icon(
                key: const Key('beauty-date-filter'),
                onPressed: _pickRange,
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(range == null ? s['beautyAnyDate'] : '${_day(range.start)} – ${_day(range.end)}'),
              ),
              if (range != null)
                IconButton(
                  key: const Key('beauty-date-clear'),
                  tooltip: s['beautyAnyDate'],
                  onPressed: () => setState(() => _range = null),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
        ),
        if (widget.salonId == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
            child: Text(s['beautyRegistryNote'], style: mutedStyle(context)),
          ),
        Expanded(
          child: BeautyPaged<ControlAppointment>(
            version: (_status, _range),
            emptyText: s['beautyAppointmentsEmpty'],
            fetch: (page, size) => widget.api.appointments(
                salonId: widget.salonId, status: _status, from: range?.start, to: range?.end, page: page, size: size),
            header: BeautyTableHeader(
              titles: [
                s['beautyNumber'], s['beautySalonMaster'], s['beautyServices'], s['beautyVisit'], s['beautyAmount'],
                s['beautyPayment'], s['beautyState'],
              ],
              flex: flex,
            ),
            row: (context, a, _) => BeautyRow(
              key: Key('beauty-appointment-${a.visit.id}'),
              flex: flex,
              onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                  builder: (_) => BeautyTheme(child: BeautyAppointmentScreen(api: widget.api, id: a.visit.id)))),
              trailing: BeautyStatusPill(a.visit.status),
              cells: [
                Text(a.visit.number, style: const TextStyle(fontWeight: FontWeight.w700)),
                TwoLine(a.salonName, a.visit.specialistName ?? s['beautyAnyMaster']),
                Text(a.visit.fullTitle),
                Text(visitTime(a.visit.start)),
                Text(priceOf(s, a.visit)),
                Text(paymentLabel(s, a.visit)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String _day(DateTime d) => '${'${d.day}'.padLeft(2, '0')}.${'${d.month}'.padLeft(2, '0')}';
}

String priceOf(Strings s, Appointment a) => '${a.priceFrom ? '${s['priceFromPrefix']} ' : ''}${formatTenge(a.price)}';

String paymentLabel(Strings s, Appointment a) {
  if (a.status == 'cancelled' || a.status == 'declined' || a.status == 'no_show') return '—';
  return switch (a.paymentStatus) {
    'succeeded' => s['beautyPayConfirmed'],
    'disputed' => s['beautyPayDisputed'],
    'created' || 'processing' when a.paymentMethod != null => s['beautyMethod_${a.paymentMethod}'],
    _ => s['beautyPayNone'],
  };
}
