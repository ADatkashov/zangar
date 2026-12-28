import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'appointment.dart';
import 'beauty_api.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'salon.dart';

/// Picks an active, available specialist. The server has no free-at-this-time list; it refuses a busy one.
Future<String?> showMasterSheet(BuildContext context, BeautyApi api, Appointment visit) => showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => FractionallySizedBox(heightFactor: .6, child: _MasterSheet(api: api, visit: visit)),
    );

class _MasterSheet extends StatefulWidget {
  const _MasterSheet({required this.api, required this.visit});
  final BeautyApi api;
  final Appointment visit;

  @override
  State<_MasterSheet> createState() => _MasterSheetState();
}

class _MasterSheetState extends State<_MasterSheet> {
  late String? _chosen = widget.visit.specialistId;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final v = widget.visit;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s['whoTakes'], style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          Text('${day(context, v.start)} · ${clock(v.start)}–${clock(v.end)}', style: t.bodySmall?.copyWith(color: z.muted)),
        ]),
      ),
      Expanded(
        child: BeautyLoad<List<Specialist>>(
          load: widget.api.specialists,
          refreshable: false,
          builder: (context, all, _) {
            final free = all.where((m) => m.active && m.available && !m.restricted).toList();
            if (free.isEmpty) return Center(child: Text(s['noMasters']));
            return Column(children: [
              Expanded(
                child: BeautyList(children: [
                  BeautyRows(children: [
                    for (final m in free)
                      Semantics(
                        inMutuallyExclusiveGroup: true,
                        checked: _chosen == m.id,
                        child: BeautyRow(
                          key: Key('master-${m.id}'),
                          initial: m.name.characters.first,
                          title: m.name,
                          onTap: () => setState(() => _chosen = m.id),
                          trailing: Icon(_chosen == m.id ? Icons.radio_button_checked : Icons.radio_button_off,
                              color: _chosen == m.id ? Theme.of(context).colorScheme.primary : z.outline),
                        ),
                      ),
                  ]),
                ]),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('master-assign'),
                      onPressed: free.any((m) => m.id == _chosen) ? () => Navigator.pop(context, _chosen) : null,
                      child: Text(s['assignAction']),
                    ),
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    ]);
  }
}
