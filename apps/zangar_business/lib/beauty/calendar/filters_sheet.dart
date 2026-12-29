import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_strings.dart';
import 'calendar_model.dart';

const _statuses = ['pending', 'confirmed', 'assigned', 'accepted', 'in_progress', 'completed', 'cancelled', 'declined', 'no_show'];

Future<BookingFilter?> showFilters(BuildContext context,
        {required BookingFilter current, required List<Specialist> masters, required List<SalonService> services}) =>
    showModalBottomSheet<BookingFilter>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(heightFactor: .85, child: _Filters(current, masters, services)),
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

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    Widget label(String key) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: ZSpace.xs),
        child: Text(s[key], style: t.labelLarge?.copyWith(color: ZangarColors.of(context).muted)));
    Widget chip(String? value, String text) => ChoiceChip(
          key: Key('filter-status-${value ?? 'all'}'),
          label: Text(text),
          showCheckmark: false,
          selected: _status == value,
          onSelected: (_) => setState(() => _status = value),
        );
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.symmetric(horizontal: ZSpace.md), children: [
          Text(s['filters'], style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          label('status'),
          Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, children: [
            chip(null, s['fAll']),
            for (final status in _statuses) chip(status, s['s_$status']),
          ]),
          if (widget.masters.isNotEmpty) label('masters'),
          for (final m in widget.masters)
            CheckboxListTile(
              key: Key('filter-master-${m.id}'),
              contentPadding: EdgeInsets.zero,
              title: Text(m.name),
              value: _masters.contains(m.id),
              onChanged: (on) => setState(() => on! ? _masters.add(m.id) : _masters.remove(m.id)),
            ),
          label('service'),
          DropdownButtonFormField<String?>(
            key: ValueKey('filter-service-$_service'),
            initialValue: widget.services.any((x) => x.id == _service) ? _service : null,
            isExpanded: true,
            items: [
              DropdownMenuItem(value: null, child: Text(s['allServices'])),
              for (final service in widget.services) DropdownMenuItem(value: service.id, child: Text(service.title)),
            ],
            onChanged: (v) => _service = v,
          ),
          const SizedBox(height: ZSpace.md),
        ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm),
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
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: FilledButton(
                key: const Key('filter-apply'),
                onPressed: () => Navigator.pop(context, BookingFilter(status: _status, masters: _masters, serviceId: _service)),
                child: Text(s['show']),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }
}
