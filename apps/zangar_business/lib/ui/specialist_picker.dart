import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'strings.dart';

Future<Specialist?> pickSpecialist(
  BuildContext context,
  List<Specialist> specialists, {
  String? assignedId,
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
    ),
  );
}

class _SpecialistPicker extends StatefulWidget {
  const _SpecialistPicker({required this.specialists, this.assignedId});

  final List<Specialist> specialists;
  final String? assignedId;

  @override
  State<_SpecialistPicker> createState() => _SpecialistPickerState();
}

class _SpecialistPickerState extends State<_SpecialistPicker> {
  Specialist? _selected;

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
                            specialist.id == widget.assignedId
                                ? s['currentlyAssigned']
                                : specialist.linked
                                ? s['linked']
                                : s['notLinked'],
                          ),
                          onTap: () => setState(() => _selected = specialist),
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
