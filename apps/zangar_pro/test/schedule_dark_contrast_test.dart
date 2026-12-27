import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/schedule_day_row.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

/// Dark tiles of the schedule: the light-theme green and blue were about 2:1 on them.
void main() {
  test('schedule icons keep 4.5:1 on the dark tiles', () {
    expect(_contrast(ScheduleDayRow.accent(JobStatus.completed, dark: true), const Color(0xFF173325)), greaterThan(4.5));
    expect(_contrast(ScheduleDayRow.accent(JobStatus.accepted, dark: true), const Color(0xFF1B2A4A)), greaterThan(4.5));
  });
}
