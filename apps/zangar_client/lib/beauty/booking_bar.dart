import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_ui.dart';

/// The docked total with the next step of a booking. [action] moves under the total when both do not fit.
class BookingBar extends StatelessWidget {
  const BookingBar({super.key, required this.price, required this.meta, required this.action});
  final String price;
  final String meta;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final total = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(price, key: const Key('booking-total'), style: ZV31Text.section.copyWith(color: z.ink)),
      Text(meta, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
    ]);
    return BeautyDock(
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth - 194 >= MediaQuery.textScalerOf(context).scale(120)
            ? Row(children: [Expanded(child: total), const SizedBox(width: 16), SizedBox(width: 178, child: action)])
            : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [total, action]),
      ),
    );
  }
}
