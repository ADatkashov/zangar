import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'strings.dart';

Future<Specialist?> pickSpecialist(
  BuildContext context,
  List<Specialist> specialists, {
  String? assignedId,
  OrdersApi? api,
  DateTime? slot,
}) {
  return showModalBottomSheet<Specialist>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _SpecialistPicker(
      specialists: specialists
          .where((specialist) => specialist.active && specialist.available)
          .toList(),
      assignedId: assignedId,
      api: api,
      slot: slot,
    ),
  );
}

class _SpecialistPicker extends StatefulWidget {
  const _SpecialistPicker({required this.specialists, this.assignedId, this.api, this.slot});

  final List<Specialist> specialists;
  final String? assignedId;
  final OrdersApi? api;

  /// Order slot used to mark specialists whose personal hours do not cover it.
  /// Advisory only: the server refuses such an assignment regardless.
  final DateTime? slot;

  @override
  State<_SpecialistPicker> createState() => _SpecialistPickerState();
}

class _SpecialistPickerState extends State<_SpecialistPicker> {
  Specialist? _selected;
  final Set<String> _outsideSchedule = {};

  @override
  void initState() {
    super.initState();
    final api = widget.api;
    final slot = widget.slot;
    if (api != null && slot != null) _loadSchedules(api, slot);
  }

  Future<void> _loadSchedules(OrdersApi api, DateTime slot) async {
    // A failed schedule load leaves the candidate selectable; the server gate stays authoritative.
    final results = await Future.wait(widget.specialists.map((person) async {
      try {
        final days = await api.specialistSchedule(person.id);
        return (person.id, days.isNotEmpty && !_within(days, slot));
      } catch (_) {
        return (person.id, false);
      }
    }));
    if (!mounted) return;
    setState(() => _outsideSchedule.addAll([for (final (id, outside) in results) if (outside) id]));
  }

  static bool _within(List<WorkDay> days, DateTime slot) {
    final rows = days.where((d) => d.weekday == slot.weekday);
    if (rows.isEmpty) return false;
    final t = '${slot.hour.toString().padLeft(2, '0')}:${slot.minute.toString().padLeft(2, '0')}';
    final w = rows.first;
    return t.compareTo(w.start) >= 0 && t.compareTo(w.end) < 0;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final colors = ZangarColors.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s['pickSpecialist'], style: theme.textTheme.titleMedium),
            const SizedBox(height: ZSpace.md),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  if (widget.specialists.isEmpty)
                    Text(s['noSpecialists'], key: const Key('no-specialists')),
                  for (final specialist in widget.specialists)
                    Padding(
                      padding: const EdgeInsets.only(bottom: ZSpace.sm),
                      child: Material(
                        color: specialist == _selected
                            ? colors.primaryContainer
                            : colors.card,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(ZSpace.radius),
                          side: BorderSide(
                            color: specialist == _selected
                                ? colors.primary
                                : colors.outline,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          key: Key('pick-${specialist.id}'),
                          leading: Icon(
                            specialist == _selected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                          ),
                          selected: specialist == _selected,
                          title: Text(specialist.name),
                          subtitle: Text(
                            _outsideSchedule.contains(specialist.id)
                                ? s['specialistOutsideSchedule']
                                : specialist.id == widget.assignedId
                                ? s['currentlyAssigned']
                                : specialist.linked
                                ? s['linked']
                                : s['notLinked'],
                          ),
                          onTap: _outsideSchedule.contains(specialist.id) ? null : () => setState(() => _selected = specialist),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: ZSpace.sm),
            FilledButton(
              key: const Key('pick-confirm'),
              onPressed: _selected == null
                  ? null
                  : () => Navigator.pop(context, _selected),
              child: Text(s['assign']),
            ),
            TextButton(
              key: const Key('pick-cancel'),
              onPressed: () => Navigator.pop(context),
              child: Text(s['cancelPicker']),
            ),
          ],
        ),
      ),
    );
  }
}
