import 'package:material_ui/material_ui.dart';

import 'banner_art.dart';
import 'home_tokens.dart';

/// One banner of the Home carousel. Pass [image] to show the server image over the art; without it the drawn artwork is used.
class ZPromoBanner extends StatelessWidget {
  const ZPromoBanner({super.key, required this.title, required this.subtitle, required this.cta, required this.onCta, this.image});
  final String title;
  final String subtitle;
  final String cta;
  final VoidCallback onCta;
  final Widget? image;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AspectRatio(
      aspectRatio: 823 / 342,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(u(40)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: c.bannerGradient, stops: const [0, 0.45, 1]),
              ),
            ),
            Positioned.fill(child: ZBannerArt(dark: dark)),
            if (image != null) Positioned.fill(child: image!),
            Padding(
              padding: EdgeInsets.fromLTRB(u(44), u(30), u(30), u(30)),
              child: LayoutBuilder(
                builder: (context, box) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: FittedBox(
                          // Never overflows: when the texts are long or the system font is large the block scales down instead.
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topLeft,
                          child: SizedBox(
                            width: box.maxWidth * 0.55,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: zHomeText(size: u(41), weight: FontWeight.w800, color: Colors.white, height: 1.18),
                                ),
                                SizedBox(height: u(8)),
                                SizedBox(
                                  width: box.maxWidth * 0.55,
                                  child: Text(
                                    subtitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: zHomeText(size: u(25), color: const Color(0xFFEDE9FF), height: 1.3),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: u(8)),
                      Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(u(34)),
                        child: InkWell(
                          key: const Key('banner-cta'),
                          borderRadius: BorderRadius.circular(u(34)),
                          onTap: onCta,
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: u(30), vertical: u(17)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    cta,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: zHomeText(size: u(28), weight: FontWeight.w700, color: const Color(0xFF14123F)),
                                  ),
                                ),
                                SizedBox(width: u(24)),
                                Icon(Icons.arrow_forward_rounded, size: u(34), color: const Color(0xFF14123F)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Carousel position dots (the active one is larger and saturated).
class ZCarouselDots extends StatelessWidget {
  const ZCarouselDots({super.key, required this.count, required this.index});
  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            margin: EdgeInsets.symmetric(horizontal: u(7.5)),
            width: i == index ? u(17) : u(14),
            height: i == index ? u(17) : u(14),
            decoration: BoxDecoration(shape: BoxShape.circle, color: i == index ? c.dotActive : c.dotIdle),
          ),
      ],
    );
  }
}
