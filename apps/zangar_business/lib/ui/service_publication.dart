import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_chrome.dart';
import 'service_form_screen.dart';
import 'service_details_screen.dart';
import 'price_format.dart';
import 'strings.dart';

/// Shows the publication confirmation for a service the server just created.
Future<void> showServicePublished(
  BuildContext context,
  ServicesApi api,
  OfferService offer,
) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ServicePublishedScreen(api: api, offer: offer),
    ),
  );
}

/// Confirmation shown right after the server creates a service, instead of
/// silently returning to the list. The card is the server row, not local input.
class ServicePublishedScreen extends StatefulWidget {
  const ServicePublishedScreen({
    super.key,
    required this.api,
    required this.offer,
  });
  final ServicesApi api;
  final OfferService offer;

  @override
  State<ServicePublishedScreen> createState() => _ServicePublishedScreenState();
}

class _ServicePublishedScreenState extends State<ServicePublishedScreen> {
  bool _busy = false;
  ServiceCategory? _category;

  @override
  void initState() {
    super.initState();
    _loadCategory();
  }

  Future<void> _loadCategory() async {
    try {
      for (final c in await widget.api.categories()) {
        if (c.id == widget.offer.categoryId && mounted) {
          setState(() => _category = c);
        }
      }
    } catch (_) {
      // category line stays hidden
    }
  }

  Future<void> _view() async {
    if (_busy) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ServiceDetailsScreen(api: widget.api, offer: widget.offer),
      ),
    );
  }

  Future<void> _addAnother() async {
    if (_busy) return;
    setState(() => _busy = true);
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ServiceFormScreen(api: widget.api),
      ),
    );
  }

  Widget _thumb(double size) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final url = widget.offer.imageUrl;
    Widget fallback() => Container(
      width: size,
      height: size,
      color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
      child: const Icon(
        Icons.handyman_outlined,
        color: Color(0xFF7025EF),
        size: 32,
      ),
    );
    if (url == null || url.isEmpty) return fallback();
    return Image.network(
      url,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stack) => fallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final offer = widget.offer;
    final category = _category?.title(s.lang);
    final buttonStyle = FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
    final outlineStyle = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
      foregroundColor: const Color(0xFF7025EF),
      side: const BorderSide(color: Color(0xFF7025EF)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
    // Server-side moderation may hold a new offer back: never claim it passed the check then.
    final pending = offer.awaitsModeration;
    final dark = theme.brightness == Brightness.dark;
    return ZIosStatusBarOnDark(child: Scaffold(
      body: DecoratedBox(
        // Ref 39: the violet header fades into the page behind the illustration.
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, .14, .36],
            colors: [
              dark ? const Color(0xFF3F1C94) : const Color(0xFF7636EF),
              dark ? const Color(0xFF2A1068) : const Color(0xFFB79AF7),
              theme.scaffoldBackgroundColor,
            ],
          ),
        ),
        child: SafeArea(
          child: ListView(
        key: const Key('svc-published'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          const Align(alignment: Alignment.centerLeft, child: BizBrand()),
          const SizedBox(height: ZSpace.xl * 2.5),
          Center(
            child: CustomPaint(
              key: const Key('svc-published-badge'),
              size: const Size(210, 170),
              painter: _PublishedBadgePainter(),
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          Text(
            s[pending ? 'svcModerationTitle' : 'svcPublishedSuccessTitle'],
            key: const Key('svc-published-title'),
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          Text(
            s[pending ? 'svcModerationNamed' : 'svcPublishedNamed'].replaceAll('{title}', offer.title),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colors.muted,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          ZCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: _thumb(76),
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              offer.title,
                              key: const Key('svc-published-offer'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: ZSpace.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: offer.active && !pending
                                  ? const Color(0xFFD9FBE7)
                                  : colors.skeleton,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              pending
                                  ? s['svcStatusModeration']
                                  : offer.active
                                  ? s['svcActiveShort']
                                  : s['svcInactive'],
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: offer.active && !pending
                                    ? const Color(0xFF067647)
                                    : colors.muted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (category != null) ...[
                        const SizedBox(height: ZSpace.xs),
                        Row(
                          children: [
                            const Icon(
                              Icons.layers_outlined,
                              color: Color(0xFF7025EF),
                              size: 18,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                category,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: ZSpace.xs),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule_outlined,
                            color: Color(0xFF7025EF),
                            size: 18,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              formatServiceDuration(s, offer.slotMinutes),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: ZSpace.xs),
                      Text(
                        formatPrice(offer.priceFrom),
                        key: const Key('svc-published-price'),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          FilledButton.icon(
            key: const Key('svc-published-view'),
            onPressed: _busy ? null : _view,
            style: buttonStyle,
            icon: const Icon(Icons.visibility_outlined),
            label: Text(s['svcViewService']),
          ),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton.icon(
            key: const Key('svc-published-add'),
            onPressed: _busy ? null : _addAnother,
            style: outlineStyle,
            icon: const Icon(Icons.add),
            label: Text(s['svcAddAnother']),
          ),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton(
            key: const Key('svc-published-done'),
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            style: outlineStyle,
            child: Text(s['svcBackToServices']),
          ),
        ],
          ),
        ),
      ),
    ));
  }
}

/// Ref 39 success illustration: rotated white rounded square with a thick
/// violet border and a green check, surrounded by short colored rays.
class _PublishedBadgePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rayColors = [
      const Color(0xFF7025EF),
      const Color(0xFFFFC400),
      const Color(0xFF22C55E),
      const Color(0xFFF43F5E),
    ];
    final rayPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7;
    const angles = [-2.6, -2.2, -1.7, -1.2, -0.7, -0.2, 0.5, 2.8];
    for (var i = 0; i < angles.length; i++) {
      final a = angles[i];
      rayPaint.color = rayColors[i % rayColors.length];
      canvas.drawLine(
        center + Offset.fromDirection(a, 72),
        center + Offset.fromDirection(a, 90),
        rayPaint,
      );
    }
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.1);
    final rect = Rect.fromCenter(center: Offset.zero, width: 128, height: 128);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(34));
    final fill = Paint()..color = Colors.white;
    canvas.drawRRect(rrect, fill);
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 15
      ..color = const Color(0xFF7025EF);
    canvas.drawRRect(rrect.deflate(7), border);
    final check = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF22C55E);
    final path = Path()
      ..moveTo(-28, 2)
      ..lineTo(-8, 22)
      ..lineTo(30, -24);
    canvas.drawPath(path, check);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
