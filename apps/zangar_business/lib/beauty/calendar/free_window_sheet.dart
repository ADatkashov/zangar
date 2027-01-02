import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import 'free_windows.dart';

enum FreeChoice { visit, block }

/// What to do with a free window of a specialist.
Future<FreeChoice?> showFreeWindow(BuildContext context, {required String master, required Span span}) =>
    showSalonSheet<FreeChoice>(context, builder: (context) {
      final s = BeautyStrings.of(context);
      final when = DateUtils.isSameDay(span.from, CityTime.now())
          ? s['today'].toLowerCase()
          : zDayMonth(span.from, Localizations.localeOf(context).languageCode);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          SalonSheetTitle(s['freeWindow'], subtitle: '$master · $when ${clock(span.from)}–${clock(span.to)}'),
          ZV31Button(
              key: const Key('free-add-visit'),
              label: s['addVisit'],
              icon: ZV31Glyph.plus,
              onPressed: () => Navigator.pop(context, FreeChoice.visit)),
          ZV31Button(
              key: const Key('free-block'),
              label: s['blockTime'],
              icon: ZV31Glyph.lock,
              style: ZV31ButtonStyle.secondary,
              onPressed: () => Navigator.pop(context, FreeChoice.block)),
        ]),
      );
    });
