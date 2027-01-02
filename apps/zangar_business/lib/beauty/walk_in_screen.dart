import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'day_strip.dart';
import 'walk_in_pickers.dart';

/// Enters a walk-in or phone visit: services, specialist, a free start of the server and who comes.
class WalkInScreen extends StatefulWidget {
  const WalkInScreen({super.key, required this.api, this.day, this.specialistId});
  final BeautyApi api;
  final DateTime? day;

  /// Preselected, e.g. from a free window.
  final String? specialistId;

  @override
  State<WalkInScreen> createState() => _WalkInScreenState();
}

class _WalkInScreenState extends State<WalkInScreen> {
  /// One key per filled form: repeating a save after a lost answer creates nothing twice.
  String _key = _newKey();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _services = <String>[];
  late String? _master = widget.specialistId;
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

  Future<void> _pickDay() async {
    final today = DateUtils.dateOnly(CityTime.now());
    final picked = await showDatePicker(
        context: context, initialDate: _date, firstDate: today, lastDate: DateUtils.addDaysToDate(today, 90));
    if (picked != null && mounted) {
      _change(() {
        _date = picked;
        _slot = null;
      });
    }
  }

  void _toggle(String id) => _change(() {
        _services.contains(id) ? _services.remove(id) : _services.add(id);
        _slot = null;
      });

  /// The chosen services as one row; before the first choice the services themselves.
  Widget _serviceChoice(BeautyStrings s, List<SalonService> all) {
    final chosen = [for (final x in all) if (_services.contains(x.id)) x];
    if (chosen.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        SalonSection(s['services']),
        SalonChips(
          keys: [for (final x in all) Key('visit-service-${x.id}')],
          labels: [for (final x in all) '${x.title} · ${money(x.price)}'],
          selected: const {},
          onSelected: (i) => _toggle(all[i].id),
        ),
      ]);
    }
    final minutes = chosen.fold(0, (n, x) => n + x.minutes);
    final price = chosen.fold(0, (n, x) => n + x.price);
    return ZV31ListRow(
      key: const Key('visit-services'),
      icon: ZV31Glyph.list,
      title: chosen.map((x) => x.title).join(' + '),
      subtitle: '$minutes ${s['min']} · ${visitPrice(s, chosen.any((x) => x.priceFrom), price)}',
      onTap: () => showVisitServices(context, all: all, chosen: _services, toggle: _toggle),
    );
  }

  Widget _masterRow(BeautyStrings s, List<Specialist> masters) {
    final chosen = masters.where((m) => m.id == _master).firstOrNull;
    return ZV31ListRow(
      key: const Key('visit-master'),
      icon: ZV31Glyph.user,
      title: chosen == null ? s['anyMaster'] : '${s['master']}: ${chosen.name}',
      subtitle: chosen == null ? s['master'] : null,
      onTap: () async {
        final id = await showVisitMasters(context, masters: masters, chosen: _master);
        if (id != null && mounted) {
          _change(() {
            _master = id.isEmpty ? null : id;
            _slot = null;
          });
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final material = MaterialLocalizations.of(context);
    final ready = _slot != null && _services.isNotEmpty && _name.text.trim().isNotEmpty && !_busy;
    return BeautyPage(
      title: s['newVisit'],
      bottom: FilledButton(key: const Key('visit-save'), onPressed: ready ? _save : null, child: Text(s['saveVisit'])),
      body: BeautyLoad<(List<SalonService>, List<Specialist>)>(
        load: _load,
        refreshable: false,
        builder: (context, data, _) {
          final (services, masters) = data;
          return BeautyList(children: [
            _serviceChoice(s, services),
            _masterRow(s, masters),
            ZV31ListRow(
              key: const Key('visit-date'),
              icon: ZV31Glyph.clock,
              title: DateUtils.isSameDay(_date, CityTime.now())
                  ? '${s['today']}, ${material.formatShortMonthDay(_date)}'
                  : capitalized(material.formatMediumDate(_date)),
              onTap: _pickDay,
            ),
            if (_services.isNotEmpty) ...[
              SalonSection(s['freeTime']),
              BeautyLoad<List<DateTime>>(
                key: ValueKey('${_services.join()} $_master $_date'),
                load: () => widget.api.slotsFor(_services, _date, specialistId: _master),
                refreshable: false,
                builder: (context, slots, _) =>
                    SlotChips(slots: slots, selected: _slot, onSelected: (v) => _change(() => _slot = v)),
              ),
            ],
            SalonLabeled(
              s['clientName'],
              TextField(
                key: const Key('visit-name'),
                controller: _name,
                maxLength: 120,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(counterText: ''),
                onChanged: (_) => _change(() {}),
              ),
            ),
            SalonLabeled(
              s['clientPhone'],
              TextField(
                key: const Key('visit-phone'),
                controller: _phone,
                maxLength: 32,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(counterText: ''),
                onChanged: (_) => _change(() {}),
              ),
            ),
            Text(s['visitNote'], style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
          ]);
        },
      ),
    );
  }
}
