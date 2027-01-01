import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import 'free_windows.dart';

enum FreeChoice { visit, block }

/// What to do with a free window of a specialist.
Future<FreeChoice?> showFreeWindow(BuildContext context, {required Specialist master, required Span span}) =>
    showSalonSheet<FreeChoice>(context, builder: (context) {
      final s = BeautyStrings.of(context);
      final when = DateUtils.isSameDay(span.from, CityTime.now())
          ? s['today'].toLowerCase()
          : MaterialLocalizations.of(context).formatShortMonthDay(span.from);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          SalonSheetTitle(s['freeWindow'], subtitle: '${master.name} · $when ${clock(span.from)}–${clock(span.to)}'),
          FilledButton(
              key: const Key('free-add-visit'),
              onPressed: () => Navigator.pop(context, FreeChoice.visit),
              child: Text(s['addVisit'])),
          OutlinedButton(
              key: const Key('free-block'),
              onPressed: () => Navigator.pop(context, FreeChoice.block),
              child: Text(s['blockTime'])),
        ]),
      );
    });
