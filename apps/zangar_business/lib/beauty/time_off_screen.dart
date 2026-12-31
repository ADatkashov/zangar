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
    final added = await showSalonSheet<bool>(context,
        builder: (_) => TimeOffSheet(
            api: widget.api, specialistId: widget.specialist.id, specialistName: widget.specialist.name));
    if (added ?? false) _changed();
  }

  /// "5–9 January" style: one day shows its hours, several days their dates.
  (String, String) _text(BuildContext context, TimeOff off) {
    final material = MaterialLocalizations.of(context);
    final from = material.formatShortMonthDay(off.from);
    if (DateUtils.isSameDay(off.from, off.to)) return (from, '${clock(off.from)}–${clock(off.to)}');
    return ('$from ${clock(off.from)} – ${material.formatShortMonthDay(off.to)} ${clock(off.to)}', '');
  }

  Future<void> _delete(TimeOff off) async {
    await beautyRun(context, () => widget.api.deleteTimeOff(widget.specialist.id, off.id));
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['timeOff'],
      subtitle: widget.specialist.name,
      body: BeautyLoad<List<TimeOff>>(
        key: ValueKey(_revision),
        load: () => widget.api.timeOffs(widget.specialist.id),
        builder: (context, all, _) {
          final now = CityTime.now();
          final shown = all.where((o) => o.to.isBefore(now) == _past).toList()..sort((a, b) => a.from.compareTo(b.from));
          return BeautyList(children: [
            ZV31Segmented<bool>(
              segments: {false: s['future'], true: s['past']},
              selected: _past,
              onSelected: (v) => setState(() => _past = v),
            ),
            if (shown.isEmpty)
              SizedBox(height: 160, child: ZEmptyState(title: s['noTimeOff']))
            else
              SalonDivided([
                for (final off in shown)
                  Row(children: [
                    Expanded(
                      child: ZV31ListRow(
                        leading: const SalonIconTile(Icons.calendar_today_outlined),
                        title: _text(context, off).$1,
                        subtitle: [_text(context, off).$2, ?off.reason].where((t) => t.isNotEmpty).join(' · '),
                        showChevron: false,
                      ),
                    ),
                    TextButton(
                      key: Key('delete-time-off-${off.id}'),
                      onPressed: () => _delete(off),
                      child: Text(s['delete']),
                    ),
                  ]),
              ]),
            OutlinedButton(key: const Key('add-time-off'), onPressed: _add, child: Text(s['addTimeOff'])),
          ]);
        },
      ),
    );
  }
}
