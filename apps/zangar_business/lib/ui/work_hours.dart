import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'strings.dart';

/// One weekday of an hours editor.
class HoursRow {
  HoursRow(this.on, this.start, this.end);
  bool on;
  String start;
  String end;

  static List<WorkDay> toDays(List<HoursRow> rows) => [
    for (var i = 0; i < rows.length; i++)
      if (rows[i].on) WorkDay(weekday: i + 1, start: rows[i].start, end: rows[i].end),
  ];

  static bool valid(List<HoursRow> rows) => rows.every((r) => !r.on || r.end.compareTo(r.start) > 0);
}

/// Asks for a time of day; null when cancelled.
Future<String?> pickHour(BuildContext context, String current) async {
  final parts = current.split(':');
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
    builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!),
  );
  if (time == null) return null;
  String p(int n) => n.toString().padLeft(2, '0');
  return '${p(time.hour)}:${p(time.minute)}';
}

/// The frame of the hours editors (BZ-V3-066/067): back bar, content and the pinned save action.
class HoursScaffold extends StatelessWidget {
  const HoursScaffold({super.key, required this.title, required this.body, this.save, this.message});

  final String title;
  final Widget body;

  /// The pinned save button; absent without the right to write the schedule.
  final Widget? save;

  /// Result of the last save, shown over the button.
  final Widget? message;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ZV31AppBar.back(title: title, backLabel: s['back'], onBack: () => Navigator.of(context).maybePop()),
          Expanded(child: body),
        ],
      ),
      bottomNavigationBar: save == null && message == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, ZSpace.xs, 20, ZSpace.md),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [?message, ?save]),
              ),
            ),
    );
  }
}

/// Weekday, its hours (each time opens the picker) and the switch. Null callbacks make the row read-only.
class HoursTile extends StatelessWidget {
  const HoursTile({
    super.key,
    required this.name,
    required this.row,
    required this.switchKey,
    required this.startKey,
    required this.endKey,
    this.onToggle,
    this.onStart,
    this.onEnd,
  });

  final String name;
  final HoursRow row;
  final Key switchKey;
  final Key startKey;
  final Key endKey;
  final ValueChanged<bool>? onToggle;
  final VoidCallback? onStart;
  final VoidCallback? onEnd;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    Widget time(Key key, String value, VoidCallback? onTap) => InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(z.radiusTag),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 32),
        child: Align(widthFactor: 1, heightFactor: 1, alignment: Alignment.topLeft, child: Text(value, style: muted)),
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 68),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                if (row.on)
                  Wrap(
                    children: [time(startKey, row.start, onStart), Text('–', style: muted), time(endKey, row.end, onEnd)],
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 32),
                    child: Align(heightFactor: 1, alignment: Alignment.topLeft, child: Text(s['dayOff'], style: muted)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Semantics(label: name, child: Switch(key: switchKey, value: row.on, onChanged: onToggle)),
        ],
      ),
    );
  }
}
