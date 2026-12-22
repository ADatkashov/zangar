import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';
import '../service/service_components.dart';

/// The chosen service: photo, title, price and rating.
class ZCheckoutServiceCard extends StatelessWidget {
  const ZCheckoutServiceCard({
    super.key,
    required this.title,
    required this.price,
    this.subtitle,
    this.rating,
    this.image,
    this.inkPrice = false,
  });
  final String title;

  /// One/two-line service summary under the title (confirmation screens); null hides it.
  final String? subtitle;

  /// Already formatted ("от 6 000 ₸"); null hides it.
  final String? price;
  final Widget? rating;
  final Widget? image;

  /// Price in ink instead of the accent price colour (the confirmation reference).
  final bool inkPrice;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final large = zLargeText(context);
    return Container(
      margin: EdgeInsets.symmetric(horizontal: u(37)),
      padding: EdgeInsets.all(u(15)),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(30)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(u(20)),
            child: SizedBox(
              width: u(large ? 170 : 235),
              height: u(153),
              child: image ?? ColoredBox(color: c.tile),
            ),
          ),
          SizedBox(width: u(29)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  key: const Key('checkout-service-title'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: zHomeText(
                    size: u(29),
                    weight: FontWeight.w800,
                    color: c.ink,
                    height: 1.2,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  SizedBox(height: u(8)),
                  Text(
                    subtitle!,
                    key: const Key('checkout-service-subtitle'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: zHomeText(size: u(26), color: c.hint, height: 1.25),
                  ),
                ],
                if (price != null) ...[
                  SizedBox(height: u(8)),
                  Text(
                    price!,
                    key: const Key('checkout-service-price'),
                    style: zHomeText(
                      size: u(35),
                      weight: FontWeight.w800,
                      color: inkPrice ? c.ink : c.price,
                      height: 1.15,
                    ),
                  ),
                ],
                if (rating != null) ...[SizedBox(height: u(8)), rating!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
