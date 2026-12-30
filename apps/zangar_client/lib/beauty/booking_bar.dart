import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';
import 'booking_draft.dart';

/// The sticky total with «Записаться», enabled once services and a time are chosen.
class BookingBar extends StatelessWidget {
  const BookingBar({super.key, required this.draft, required this.onBook});
  final BookingDraft draft;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      decoration: BoxDecoration(color: c.page, border: Border(top: BorderSide(color: c.cardBorder))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(u(37), u(18), u(37), u(18)),
          child: Row(children: [
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s['beTotal'].replaceAll('{n}', '${draft.minutes}'), style: zHomeText(size: u(25), color: c.hint)),
                Text(priceText(s, draft.price, from: draft.priceFrom), key: const Key('booking-total'), style: zHomeText(size: u(40), weight: FontWeight.w800, color: c.ink)),
              ]),
            ),
            SizedBox(width: u(20)),
            SizedBox(width: u(360), child: BeautyButton(key: const Key('booking-book'), label: s['beBook'], onPressed: draft.complete ? onBook : null)),
          ]),
        ),
      ),
    );
  }
}
