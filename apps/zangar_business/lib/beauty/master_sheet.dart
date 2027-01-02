import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'calendar/calendar_model.dart';
import 'calendar/counts.dart';

/// Picks an active, available specialist. The server has no free-at-this-time list; it refuses a busy one.
Future<String?> showMasterSheet(BuildContext context, BeautyApi api, Appointment visit) =>
    showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: false,
        builder: (context) => _MasterSheet(api: api, visit: visit));

class _MasterSheet extends StatefulWidget {
  const _MasterSheet({required this.api, required this.visit});
  final BeautyApi api;
  final Appointment visit;

  @override
  State<_MasterSheet> createState() => _MasterSheetState();
}

class _MasterSheetState extends State<_MasterSheet> {
  late String? _chosen = widget.visit.specialistId;

  Future<(List<Specialist>, List<Appointment>)> _load() async {
    final day = DateUtils.dateOnly(widget.visit.start);
    final (all, visits) =
        await (widget.api.specialists(), widget.api.appointmentList(from: day, to: day)).wait;
    return (all, visits.items.where((v) => DateUtils.isSameDay(v.start, day) && occupies(v)).toList());
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final v = widget.visit;
    final today = DateUtils.isSameDay(v.start, CityTime.now());
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .7),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: ZV31SheetHeader(
              title: s['whoTakes'],
              subtitle: '${v.fullTitle} · ${clock(v.start)}',
              closeLabel: MaterialLocalizations.of(context).closeButtonLabel),
        ),
        Flexible(
          child: BeautyLoad<(List<Specialist>, List<Appointment>)>(
            load: _load,
            refreshable: false,
            builder: (context, data, _) {
              final (all, visits) = data;
              final free = all.where((m) => m.active && m.available && !m.restricted).toList();
              if (free.isEmpty) {
                return Padding(padding: const EdgeInsets.all(20), child: Text(s['noMasters'], textAlign: TextAlign.center));
              }
              return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Flexible(
                  child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 12, 20, 4), children: [
                    for (final m in free) Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _Choice(
                        key: Key('master-${m.id}'),
                        name: m.name,
                        note: '${bookingCount(s.lang, visits.where((x) => x.specialistId == m.id).length)}'
                            ' ${s[today ? 'today' : 'visitsOnDay'].toLowerCase()}',
                        chosen: _chosen == m.id,
                        onTap: () => setState(() => _chosen = m.id),
                      ),
                    ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: FilledButton(
                    key: const Key('master-assign'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                    onPressed: free.any((m) => m.id == _chosen) ? () => Navigator.pop(context, _chosen) : null,
                    child: Text(s['assignAction']),
                  ),
                ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

/// One specialist as a radio card.
class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.name, required this.note, required this.chosen, required this.onTap});
  final String name;
  final String note;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusControl);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: chosen,
      child: Material(
        color: chosen ? z.primarySoft : z.surface,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: chosen ? z.primary : z.divider)),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              SalonInitials(name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                  Text(note, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ]),
              ),
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: chosen ? z.primary : z.controlBorder, width: chosen ? 7 : 2),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
