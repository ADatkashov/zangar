import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/booking_transport.dart' show BookingApiException;
import '../ui/strings.dart';

/// Home Services answers this while its direction switch is off: nothing new can be ordered, while orders
/// already placed are served to the end.
bool isDirectionClosed(Object? error) => error is BookingApiException && error.code == 'feature_disabled';

/// The honest closed state shown where new business would start.
class DirectionClosedCard extends StatelessWidget {
  const DirectionClosedCard({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      key: const Key('direction-closed'),
      width: double.infinity,
      margin: EdgeInsets.all(u(20)),
      padding: EdgeInsets.all(u(40)),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(ZV2.cardRadius), border: Border.all(color: c.cardBorder)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.pause_circle_outline_rounded, size: u(96), color: c.accent),
        SizedBox(height: u(18)),
        Text(s['hsClosedTitle'], textAlign: TextAlign.center, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.25)),
        SizedBox(height: u(10)),
        Text(s['hsClosedBody'], textAlign: TextAlign.center, style: zHomeText(size: u(28), color: c.hint, height: 1.35)),
      ]),
    );
  }
}
