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

/// Appointment registry (`GET /control/appointments`), V3.1 127:248080 and phone 127:252188: status, salon and visit
/// date filters, server pages. The registry never carries client identity; the API has no specialist filter.
class BeautyAppointmentsScreen extends StatefulWidget {
  const BeautyAppointmentsScreen({super.key, required this.api});
  final BeautyControlApi api;

  @override
  State<BeautyAppointmentsScreen> createState() => _BeautyAppointmentsScreenState();
}

class _BeautyAppointmentsScreenState extends State<BeautyAppointmentsScreen> {
  static const _pageSize = 20;
  String _status = 'all';
  String _salon = '';
  DateTimeRange? _range;
  int _page = 0;

  /// Salons to filter by, and how many visits wait for their salon; either stays empty when it cannot be read.
  Map<String, String> _salons = const {};
  int? _waiting;

  @override
  void initState() {
    super.initState();
    _loadFilters();
  }

  Future<void> _loadFilters() async {
    try {
      final salons = await widget.api.salons(size: 100);
      final waiting = await widget.api.appointments(status: 'pending', size: 1);
      if (!mounted) return;
      setState(() {
        _salons = {for (final salon in salons.items) salon.id: salon.name};
        _waiting = waiting.total;
      });
    } on BeautyException {
      // The list below reports the failure; the filters that need these are left out.
    }
  }

  void _filter(VoidCallback change) => setState(() {
        change();
        _page = 0;
      });

  Future<void> _pickRange() async {
    final now = CityTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _range,
    );
    if (picked != null && mounted) _filter(() => _range = picked);
  }

  @override
  Widget build(BuildContext context) => PeopleTheme(
        builder: (context) => LayoutBuilder(builder: (context, bounds) => _content(context, phone: bounds.maxWidth < 600)),
      );

  Widget _content(BuildContext context, {required bool phone}) {
    final s = Strings.of(context);
    final range = _range;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(phone ? 20 : 24, phone ? 0 : 16, phone ? 20 : 24, 0),
          child: phone ? _phoneFilters(context) : _filters(context),
        ),
        Expanded(
          child: BeautyLoad<BeautyPageOf<ControlAppointment>>(
            version: (_status, _salon, _range, _page),
            load: () => widget.api.appointments(
              salonId: _salon.isEmpty ? null : _salon,
              status: _status == 'all' ? null : _status,
              from: range?.start,
              to: range?.end,
              page: _page,
              size: _pageSize,
            ),
            builder: (context, data, _) {
              if (data.total == 0) {
                return ZStateView(key: const Key('beauty-empty'), icon: Icons.inbox_outlined, title: s['beautyAppointmentsEmpty']);
              }
              final pager = BeautyPager(data: data, page: _page, pageSize: _pageSize, onPage: (v) => setState(() => _page = v));
              return ListView(
                padding: phone ? const EdgeInsets.only(top: 8, bottom: 24) : const EdgeInsets.fromLTRB(24, 16, 24, 24),
                children: phone
                    ? [
                        for (final a in data.items) ...[_item(context, a), const Divider(height: 1)],
                        if (data.total > _pageSize) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: pager),
                      ]
                    : [_table(context, data.items), pager],
              );
            },
          ),
        ),
      ],
    );
  }

  String _dates(Strings s, String neutral) {
    final range = _range;
    return range == null ? s[neutral] : '${beautyDate(s, range.start)} – ${beautyDate(s, range.end)}';
  }

  Widget _clearDates(BuildContext context) => IconButton(
        key: const Key('beauty-date-clear'),
        tooltip: Strings.of(context)['beautyAnyDate'],
        onPressed: () => _filter(() => _range = null),
        icon: const Icon(Icons.close),
      );

  Widget _phoneFilters(BuildContext context) {
    final s = Strings.of(context);
    final waiting = _waiting;
    return Wrap(
      spacing: 8,
      children: [
        PChip(
          key: const Key('beauty-chip-all'),
          label: s['filterAll'],
          selected: _status == 'all',
          onTap: () => _filter(() => _status = 'all'),
        ),
        PChip(
          key: const Key('beauty-chip-waiting'),
          label: waiting == null ? s['beautyChipWaiting'] : '${s['beautyChipWaiting']} · $waiting',
          selected: _status == 'pending',
          onTap: () => _filter(() => _status = 'pending'),
        ),
        PChip(key: const Key('beauty-date-filter'), label: _dates(s, 'beautyChipDate'), selected: _range != null, onTap: _pickRange),
        if (_range != null) _clearDates(context),
      ],
    );
  }

  Widget _filters(BuildContext context) {
    final s = Strings.of(context);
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
          options: {'all': s['filterAll'], for (final v in beautyStatuses) v: beautyStatusLabel(s, v)},
          onSelected: (v) => _filter(() => _status = v),
        ),
        if (_salons.isNotEmpty)
          PFilterChip(
            key: const Key('beauty-salon-filter'),
            label: s['beautySalon'],
            value: _salon,
            neutral: '',
            options: {'': s['filterAll'], ..._salons},
            onSelected: (v) => _filter(() => _salon = v),
          ),
        OutlinedButton.icon(
          key: const Key('beauty-date-filter'),
          // The same 36 px chip as the filters beside it; the tap target stays 48 px.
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
          label: Text(_dates(s, 'beautyAnyDate')),
        ),
        if (_range != null) _clearDates(context),
        Text(s['beautyRegistryNote'], style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
      ],
    );
  }

  void _open(ControlAppointment a) => Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => BeautyTheme(child: BeautyAppointmentScreen(api: widget.api, id: a.visit.id)),
      ));

  Widget _item(BuildContext context, ControlAppointment a) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return InkWell(
      key: Key('beauty-appointment-${a.visit.id}'),
      onTap: () => _open(a),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('${a.visit.number} · ${a.salonName}', style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
                ),
                const SizedBox(width: 8),
                appointmentTag(s, a.visit.status, short: true),
              ],
            ),
            const SizedBox(height: 6),
            Text(a.visit.fullTitle, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text('${a.visit.specialistName ?? s['beautyAnyMaster']} · ${formatWhen(s.lang, a.visit.start)}', style: muted),
                ),
                const SizedBox(width: 8),
                Text(amountOf(s, a.visit), style: ZV31Text.captionStrong.copyWith(color: z.ink)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _table(BuildContext context, List<ControlAppointment> items) {
    final s = Strings.of(context);
    return PTable(
      minWidth: 900,
      columns: [
        pFixed(s['beautyNumber'], 120),
        pFlex(s['beautySalonMaster'], 3),
        pFlex(s['beautyServices'], 2),
        pFixed(s['beautyVisit'], 130),
        pFixed(s['beautyAmount'], 120),
        pFlex(s['beautyPayment'], 2),
        pFixed(s['beautyState'], 170),
      ],
      rows: [
        for (final a in items)
          () {
            final master = a.visit.specialistName ?? s['beautyAnyMaster'];
            final tag = appointmentTag(s, a.visit.status);
            final when = formatWhen(s.lang, a.visit.start);
            return (
              key: Key('beauty-appointment-${a.visit.id}'),
              onTap: () => _open(a),
              selected: false,
              cells: <Widget>[
                Text(a.visit.number),
                PTitleCell(title: Text(a.salonName), caption: master),
                Text(a.visit.fullTitle),
                Text(when),
                Text(amountOf(s, a.visit)),
                Text(paymentLabel(s, a.visit)),
                tag,
              ],
              narrow: PNarrowRow(
                title: Text('${a.visit.number} · ${a.salonName}'),
                lines: ['$master · ${a.visit.fullTitle}', '$when · ${amountOf(s, a.visit)} · ${paymentLabel(s, a.visit)}'],
                trailing: tag,
              ),
            );
          }(),
      ],
    );
  }
}
