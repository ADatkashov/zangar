import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import 'calendar_model.dart';

/// The chips of BZ-V3-143; the other statuses are behind the group chips of the list.
const _statuses = ['pending', 'confirmed', 'assigned'];

Future<BookingFilter?> showFilters(BuildContext context,
        {required BookingFilter current, required List<Specialist> masters, required List<SalonService> services}) =>
    showSalonSheet<BookingFilter>(
      context,
      builder: (_) => FractionallySizedBox(heightFactor: .67, child: _Filters(current, masters, services)),
    );

class _Filters extends StatefulWidget {
  const _Filters(this.current, this.masters, this.services);
  final BookingFilter current;
  final List<Specialist> masters;
  final List<SalonService> services;

  @override
  State<_Filters> createState() => _FiltersState();
}

class _FiltersState extends State<_Filters> {
  late String? _status = widget.current.status;
  late Set<String> _masters = {...widget.current.masters};
  late String? _service = widget.current.serviceId;

  List<Widget> _groups(BeautyStrings s) {
    Widget chip(String key, String text, bool selected, VoidCallback onTap) =>
        SalonChip(key: Key(key), label: text, selected: selected, onTap: () => setState(onTap));
    Widget group(String title, List<Widget> chips) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 16),
          SalonSection(title),
          const SizedBox(height: 20),
          Wrap(spacing: 8, runSpacing: 8, children: chips),
        ]);
    return [
      group(s['status'], [
        chip('filter-status-all', s['fAll'], _status == null, () => _status = null),
        for (final status in _statuses)
          chip('filter-status-$status', s['s_$status'], _status == status, () => _status = status),
      ]),
      if (widget.masters.isNotEmpty)
        group(s['masters'], [
          chip('filter-master-all', s['fAll'], _masters.isEmpty, () => _masters = {}),
          for (final m in widget.masters)
            chip('filter-master-${m.id}', shortName(m.name, [for (final x in widget.masters) x.name]), _masters.contains(m.id),
                () => _masters.contains(m.id) ? _masters.remove(m.id) : _masters.add(m.id)),
        ]),
      group(s['services'], [
        chip('filter-service-all', s['allServices'], _service == null, () => _service = null),
        for (final service in widget.services)
          chip('filter-service-${service.id}', service.title, _service == service.id, () => _service = service.id),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return Column(children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: SalonSheetTitle(s['filters'])),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), children: _groups(s)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Row(children: [
          Expanded(
            child: OutlinedButton(
              key: const Key('filter-reset'),
              onPressed: () => setState(() {
                _status = null;
                _masters = {};
                _service = null;
              }),
              child: Text(s['reset']),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              key: const Key('filter-apply'),
              onPressed: () => Navigator.pop(context, BookingFilter(status: _status, masters: _masters, serviceId: _service)),
              child: Text(s['show']),
            ),
          ),
        ]),
      ),
    ]);
  }
}
