import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'calendar_format.dart';
import 'order_presentation.dart';
import 'strings.dart';

/// Time, service, one line of context and the status.
class CalendarOrderRow extends StatelessWidget {
  const CalendarOrderRow({super.key, required this.order, required this.subtitle, required this.onTap});

  final Order order;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final badge = ZStatusBadge(kind: kindOf(order.status), label: statusLabel(s, order.status));
    return InkWell(
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, box) {
          final beside = scale <= 1.2 && box.maxWidth >= 340 && badge.label.length <= 9;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              crossAxisAlignment: beside ? CrossAxisAlignment.center : CrossAxisAlignment.start,
              children: [
                SizedBox(width: 48 * scale, child: Text(clockText(order.slot), style: ZV31Text.subtitle.copyWith(color: z.ink))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(order.serviceTitle, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                      Text(subtitle, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                      if (!beside) Padding(padding: const EdgeInsets.only(top: 4), child: badge),
                    ],
                  ),
                ),
                if (beside) ...[const SizedBox(width: ZSpace.xs), badge],
              ],
            ),
          );
        },
      ),
    );
  }
}
