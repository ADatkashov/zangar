import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'day_strip.dart';

/// Enters a walk-in or phone visit: services, specialist, a free start of the server and who comes.
class WalkInScreen extends StatefulWidget {
  const WalkInScreen({super.key, required this.api, this.day});
  final BeautyApi api;
  final DateTime? day;

  @override
  State<WalkInScreen> createState() => _WalkInScreenState();
}

class _WalkInScreenState extends State<WalkInScreen> {
  /// One key per filled form: repeating a save after a lost answer creates nothing twice.
  String _key = _newKey();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _services = <String>[];
  String? _master;
  late DateTime _date = _firstDay();
  DateTime? _slot;
  bool _busy = false;

  static String _newKey() {
    final random = Random.secure();
    return List.generate(24, (_) => random.nextInt(16).toRadixString(16)).join();
  }

  DateTime _firstDay() {
    final today = DateUtils.dateOnly(CityTime.now());
    final day = widget.day;
    return day == null || day.isBefore(today) ? today : DateUtils.dateOnly(day);
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  /// A changed form is a new request.
  void _change(VoidCallback change) => setState(() {
        change();
        _key = _newKey();
      });

  Future<(List<SalonService>, List<Specialist>)> _load() async {
    final (services, masters) = (await widget.api.services(), await widget.api.specialists());
    return (
      [for (final s in services) if (s.active && !s.suspended) s],
      [for (final m in masters) if (m.active && !m.restricted) m],
    );
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final phone = _phone.text.trim();
    final ok = await beautyRun(
        context,
        () => widget.api.createVisit(
              key: _key,
              serviceIds: _services,
              specialistId: _master,
              slot: _slot!,
              clientName: _name.text.trim(),
              clientPhone: phone.isEmpty ? null : phone,
            ));
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    final ready = _slot != null && _services.isNotEmpty && _name.text.trim().isNotEmpty && !_busy;
    return BeautyPage(
      title: s['addVisit'],
      bottom: FilledButton(key: const Key('visit-save'), onPressed: ready ? _save : null, child: Text(s['save'])),
      body: BeautyLoad<(List<SalonService>, List<Specialist>)>(
        load: _load,
        refreshable: false,
        builder: (context, data, _) {
          final (services, masters) = data;
          return BeautyList(children: [
            Text(s['services'], style: t.titleSmall),
            Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, children: [
              for (final service in services)
                FilterChip(
                  key: Key('visit-service-${service.id}'),
                  label: Text('${service.title} · ${money(service.price)}'),
                  selected: _services.contains(service.id),
                  onSelected: (on) => _change(() {
                    on ? _services.add(service.id) : _services.remove(service.id);
                    _slot = null;
                  }),
                ),
            ]),
            DropdownButtonFormField<String?>(
              key: const Key('visit-master'),
              initialValue: _master,
              isExpanded: true,
              decoration: InputDecoration(labelText: s['master']),
              items: [
                DropdownMenuItem<String?>(value: null, child: Text(s['anyMaster'])),
                for (final m in masters) DropdownMenuItem<String?>(value: m.id, child: Text(m.name)),
              ],
              onChanged: (id) => _change(() {
                _master = id;
                _slot = null;
              }),
            ),
            DayStrip(selected: _date, onSelected: (d) => _change(() {
              _date = d;
              _slot = null;
            })),
            if (_services.isNotEmpty)
              BeautyLoad<List<DateTime>>(
                key: ValueKey('${_services.join()} $_master $_date'),
                load: () => widget.api.slotsFor(_services, _date, specialistId: _master),
                refreshable: false,
                builder: (context, slots, _) =>
                    SlotChips(slots: slots, selected: _slot, onSelected: (v) => _change(() => _slot = v)),
              ),
            TextField(
              key: const Key('visit-name'),
              controller: _name,
              maxLength: 120,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: s['clientName']),
              onChanged: (_) => _change(() {}),
            ),
            TextField(
              key: const Key('visit-phone'),
              controller: _phone,
              maxLength: 32,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: s['clientPhone']),
              onChanged: (_) => _change(() {}),
            ),
          ]);
        },
      ),
    );
  }
}
