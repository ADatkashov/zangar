import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../partners/partners_api.dart';
import '../specialists/specialist_profile_api.dart';
import 'localization/wire_strings.dart';
import 'people_v31.dart';
import 'strings.dart';

/// The working week as the frames write it: neighbouring days with the same hours share a row, missing days are off.
class SpecialistScheduleRows extends StatelessWidget {
  const SpecialistScheduleRows({super.key, required this.id, required this.days, required this.onRetry});
  final String id;
  final Future<List<ScheduleDay>> days;
  final VoidCallback onRetry;

  static const _names = ['wdMon', 'wdTue', 'wdWed', 'wdThu', 'wdFri', 'wdSat', 'wdSun'];

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final muted = ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted);
    return FutureBuilder<List<ScheduleDay>>(
      key: Key('sp-schedule-$id'),
      future: days,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 40);
        final week = snapshot.data;
        if (snapshot.hasError || week == null) {
          return Row(
            key: const Key('sp-schedule-error'),
            children: [
              Expanded(child: Text(s['dirFailed'], style: muted)),
              TextButton(onPressed: onRetry, child: Text(s['retry'])),
            ],
          );
        }
        if (week.isEmpty) return Text(s['spNoSchedule'], key: const Key('sp-schedule-empty'), style: muted);
        final hours = [
          for (var day = 1; day <= 7; day++)
            [for (final d in week.where((d) => d.weekday == day)) '${d.start}–${d.end}'].join(', '),
        ];
        final rows = <Widget>[];
        var from = 0;
        for (var i = 1; i <= 7; i++) {
          if (i < 7 && hours[i] == hours[from]) continue;
          final label = i - from == 1 ? s[_names[from]] : '${s[_names[from]]}–${s[_names[i - 1]]}';
          rows.add(PLine(label, hours[from].isEmpty ? w['spfDayOff'] : hours[from], key: Key('sp-schedule-day-${from + 1}')));
          from = i;
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
      },
    );
  }
}

/// The specialist's documents; they are uploaded from the Pro app.
class SpecialistDocumentRows extends StatelessWidget {
  const SpecialistDocumentRows({super.key, required this.documents});
  final List<SpecialistDocument> documents;

  @override
  Widget build(BuildContext context) {
    final w = WireStrings.of(context);
    return Column(
      key: const Key('spf-documents'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (documents.isEmpty)
          Text(
            w['spfDocumentsEmpty'],
            key: const Key('spf-documents-empty'),
            style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
          )
        else
          for (final d in documents) PLine(w.wire('spfDoc', d.kind), w.wire('spfDocSt', d.status)),
      ],
    );
  }
}
