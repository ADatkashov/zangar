import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_palette.dart';

Widget _mintBlob(BuildContext context, double width, double height, Widget child) {
  final z = ZangarColors.of(context);
  return Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [z.primary.withValues(alpha: 0.07), z.primary.withValues(alpha: 0.16)],
      ),
      borderRadius: BorderRadius.circular(height / 2),
    ),
    child: Center(child: child),
  );
}

/// Ref 5 waiting illustration: specialist — clock — company medallions on a mint blob.
class ProWaitingIllustration extends StatelessWidget {
  const ProWaitingIllustration({super.key});

  Widget _medallion(BuildContext context, IconData icon, double size) {
    final z = ZangarColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: z.card,
        shape: BoxShape.circle,
        border: Border.all(color: z.primary, width: 2),
      ),
      child: Icon(icon, color: z.primary, size: size * 0.52),
    );
  }

  Widget _dots(BuildContext context) {
    final z = ZangarColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++) ...[
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => _mintBlob(
    context,
    290,
    150,
    Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _medallion(context, Icons.person, 64),
        const SizedBox(width: 10),
        _dots(context),
        const SizedBox(width: 10),
        _medallion(context, Icons.schedule, 54),
        const SizedBox(width: 10),
        _dots(context),
        const SizedBox(width: 10),
        _medallion(context, Icons.apartment, 64),
      ],
    ),
  );
}

/// Ref 9 deactivated illustration: ID badge with a red close badge on a mint blob.
class ProDeactivatedIllustration extends StatelessWidget {
  const ProDeactivatedIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return _mintBlob(
      context,
      260,
      160,
      Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: z.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: z.primary, width: 2),
            ),
            child: Icon(Icons.badge_outlined, color: z.primary, size: 56),
          ),
          Positioned(
            right: -14,
            bottom: -10,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: z.danger, shape: BoxShape.circle),
              child: const Icon(Icons.close, color: Colors.white, size: 22),
            ),
          ),
        ],
      ),
    );
  }
}

/// Refs 81–83/85 empty-list illustration: clipboard with checklist rows (or a review
/// card with grey stars) on a mint blob, calendar badge for the orders variant.
class ProClipboardIllustration extends StatelessWidget {
  const ProClipboardIllustration({super.key, this.stars = false});
  final bool stars;

  Widget _bar(BuildContext context, double width) {
    final z = ZangarColors.of(context);
    return Container(
      width: width,
      height: 8,
      decoration: BoxDecoration(color: z.skeleton, borderRadius: BorderRadius.circular(4)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 168,
          height: 168,
          decoration: BoxDecoration(color: z.primary.withValues(alpha: 0.1), shape: BoxShape.circle),
        ),
        Container(
          width: 118,
          height: 148,
          padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
          decoration: BoxDecoration(
            color: z.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: z.primary, width: 2.5),
          ),
          child: stars
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: ProPalette.tile(dark), shape: BoxShape.circle),
                      child: Icon(Icons.person, color: z.primary.withValues(alpha: 0.55), size: 24),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < 5; i++) ...[Icon(Icons.star, color: z.outline, size: 15), const SizedBox(width: 2)],
                      ],
                    ),
                    const SizedBox(height: 12),
                    _bar(context, 70),
                    const SizedBox(height: 8),
                    _bar(context, 46),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      Row(
                        children: [
                          Icon(
                            i < 2 ? Icons.check_box_outlined : Icons.check_box_outline_blank,
                            color: z.primary.withValues(alpha: i < 2 ? 1 : 0.5),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          _bar(context, i == 0 ? 58 : 44),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
        ),
        Positioned(
          top: -8,
          child: Container(
            width: 46,
            height: 18,
            decoration: BoxDecoration(color: z.primary, borderRadius: BorderRadius.circular(9)),
          ),
        ),
        if (!stars)
          Positioned(
            top: 8,
            right: 6,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: ProPalette.tile(dark), shape: BoxShape.circle),
              child: Icon(Icons.calendar_month_outlined, color: z.primary, size: 26),
            ),
          ),
      ],
    );
  }
}

/// Ref 86 offline illustration: wifi-off tile on a mint blob.
class ProOfflineIllustration extends StatelessWidget {
  const ProOfflineIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return _mintBlob(
      context,
      280,
      160,
      Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(color: z.card, borderRadius: BorderRadius.circular(24)),
        child: Icon(Icons.wifi_off, color: z.primary, size: 52),
      ),
    );
  }
}

/// Ref 87 server-error illustration: stacked server bars with a red warning badge.
class ProServerIllustration extends StatelessWidget {
  const ProServerIllustration({super.key});

  Widget _serverBar(BuildContext context) {
    return Container(
      width: 150,
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: const Color(0xFF8E97A6), borderRadius: BorderRadius.circular(8)),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 8,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(4)),
          ),
          const Spacer(),
          for (var i = 0; i < 3; i++) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: i == 0 ? const Color(0xFF4ADE80) : const Color(0xFFFACC15),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return _mintBlob(
      context,
      280,
      150,
      Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _serverBar(context),
              const SizedBox(height: 8),
              _serverBar(context),
              const SizedBox(height: 8),
              _serverBar(context),
            ],
          ),
          Positioned(
            right: 28,
            bottom: -8,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: z.danger, shape: BoxShape.circle),
              child: const Icon(Icons.error_outline, color: Colors.white, size: 26),
            ),
          ),
        ],
      ),
    );
  }
}
