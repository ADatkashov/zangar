import 'package:material_ui/material_ui.dart';

import 'localization/settings_v31_loc.dart';
import 'strings.dart';

/// The time of a feed row: `09:41` today, `вчера, 14:50`, otherwise the date.
String feedWhen(BuildContext context, DateTime at) {
  final t = at.toLocal();
  final now = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final time = '${two(t.hour)}:${two(t.minute)}';
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(t.year, t.month, t.day)).inDays;
  return switch (days) {
    0 => time,
    1 => '${SettingsV31Strings.of(context)['yesterday']}, $time',
    _ => formatWhen(Strings.of(context).lang, t),
  };
}
