import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'time_off_sheet.dart';

class TimeOffScreen extends StatefulWidget {
  const TimeOffScreen({super.key, required this.api, required this.specialist});
  final BeautyApi api;
  final Specialist specialist;

  @override
  State<TimeOffScreen> createState() => _TimeOffScreenState();
}

class _TimeOffScreenState extends State<TimeOffScreen> {
  bool _past = false;
  int _revision = 0;

  void _changed() {
    if (mounted) setState(() => _revision++);
  }

  Future<void> _add() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => TimeOffSheet(api: widget.api, specialistId: widget.specialist.id),
    );
    if (added ?? false) _changed();
  }

  String _range(BuildContext context, TimeOff off) {
    final material = MaterialLocalizations.of(context);
    String at(DateTime d) => '${material.formatShortMonthDay(d)} ${clock(d)}';
    return '${at(off.from)} – ${at(off.to)}';
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['timeOff'],
      subtitle: widget.specialist.name,
      bottom: FilledButton.icon(key: const Key('add-time-off'), onPressed: _add, icon: const Icon(Icons.add), label: Text(s['addTimeOff'])),
      pills: BeautyPills(
        labels: [s['future'], s['past']],
        selected: _past ? 1 : 0,
        onSelected: (i) => setState(() => _past = i == 1),
      ),
      body: BeautyLoad<List<TimeOff>>(
        key: ValueKey(_revision),
        load: () => widget.api.timeOffs(widget.specialist.id),
        builder: (context, all, _) {
          final now = CityTime.now();
          final shown = all.where((o) => o.to.isBefore(now) == _past).toList()..sort((a, b) => a.from.compareTo(b.from));
          if (shown.isEmpty) return BeautyList(children: [SizedBox(height: 300, child: ZEmptyState(title: s['noTimeOff']))]);
          return BeautyList(children: [
            BeautyRows(children: [
              for (final off in shown)
                BeautyRow(
                  icon: Icons.block,
                  title: _range(context, off),
                  subtitle: off.reason,
                  trailing: IconButton(
                    key: Key('delete-time-off-${off.id}'),
                    tooltip: s['delete'],
                    icon: const Icon(Icons.close),
                    onPressed: () async {
                      await beautyRun(context, () => widget.api.deleteTimeOff(widget.specialist.id, off.id));
                      _changed();
                    },
                  ),
                ),
            ]),
          ]);
        },
      ),
    );
  }
}
