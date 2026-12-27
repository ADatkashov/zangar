import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';
import '../service/service_components.dart';

/// The created order on the success screen: photo, title, price, date/time and address.
class ZOrderResultCard extends StatelessWidget {
  const ZOrderResultCard({
    super.key,
    required this.title,
    required this.price,
    required this.when,
    required this.address,
    this.image,
  });
  final String title;
  final String? price;
  final String when;
  final String address;
  final Widget? image;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final large = zLargeText(context);
    final head = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: zHomeText(
              size: u(29),
              weight: FontWeight.w800,
              color: c.ink,
              height: 1.2,
            ),
          ),
        ),
        if (price != null && !large) ...[
          SizedBox(width: u(10)),
          Text(
            price!,
            style: zHomeText(
              size: u(33),
              weight: FontWeight.w800,
              color: c.price,
              height: 1.2,
            ),
          ),
        ],
      ],
    );
    return Container(
      margin: EdgeInsets.symmetric(horizontal: u(30)),
      padding: EdgeInsets.all(u(20)),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(30)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(u(20)),
            child: SizedBox(
              width: u(large ? 130 : 180),
              height: u(153),
              child: image ?? ColoredBox(color: c.tile),
            ),
          ),
          SizedBox(width: u(26)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                head,
                if (price != null && large) ...[
                  SizedBox(height: u(4)),
                  Text(
                    price!,
                    style: zHomeText(
                      size: u(33),
                      weight: FontWeight.w800,
                      color: c.price,
                      height: 1.2,
                    ),
                  ),
                ],
                SizedBox(height: u(12)),
                _line(context, Icons.calendar_today_outlined, when),
                SizedBox(height: u(8)),
                _line(context, Icons.location_on_outlined, address),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, IconData icon, String text) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: u(36), color: c.icon),
        SizedBox(width: u(12)),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: zHomeText(size: u(24), color: c.ink, height: 1.25),
          ),
        ),
      ],
    );
  }
}
