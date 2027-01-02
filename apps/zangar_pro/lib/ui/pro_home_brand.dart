import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'schedule_format.dart' show formatWeekdayName;
import 'strings.dart';

/// «ZANGAR Pro» and today's date over the home tab (both domains).
class ProHomeBrand extends StatelessWidget {
  const ProHomeBrand({super.key});

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final s = Strings.of(context);
    final now = CityTime.now();
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: 'ZANGAR PRO',
            child: ExcludeSemantics(
              // With the mark the lockup is wider than a 320 dp header leaves: it shrinks instead of overflowing.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: 26, height: 22, child: CustomPaint(painter: ZangarMarkPainter(z.primary))),
                    const SizedBox(width: 7),
                    Text(
                      'ZANGAR',
                      style: TextStyle(
                        fontFamily: zV31FontFamily,
                        color: z.ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        height: 1.2,
                        letterSpacing: .4,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                      decoration: BoxDecoration(color: z.primary, borderRadius: BorderRadius.circular(999)),
                      child: Text('PRO', style: TextStyle(color: z.onPrimary, fontWeight: FontWeight.w800, fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Text(
            '${formatWeekdayName(s.lang, now.weekday)}, ${formatDayLong(s.lang, now)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ZV31Text.micro.copyWith(fontWeight: FontWeight.w500, height: 1.25, color: z.muted),
          ),
        ],
      ),
    );
  }
}
