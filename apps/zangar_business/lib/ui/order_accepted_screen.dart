import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'order_presentation.dart' show orderAddress, priceText;
import 'biz_colors.dart';
import 'order_map_actions.dart';
import 'strings.dart';

/// Ref 20: «Заказ принят» — shown after the ref-19 sheet confirms, with
/// the order facts and the two exits: assign the specialist (the picker
/// flow owns the rest) or return to the order.
class OrderAcceptedScreen extends StatelessWidget {
  const OrderAcceptedScreen({super.key, required this.order, required this.onAssign, this.onCall});
  final Order order;
  final Future<void> Function() onAssign;
  final Future<void> Function()? onCall;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final price = priceText(s, order);
    return ZIosStatusBarOnDark(child: Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            // Ref 20: the violet fades out behind the heading so the dark title and muted subtitle stay readable.
            end: dark ? Alignment.center : const Alignment(0, -0.4),
            colors: dark
                ? const [Color(0xFF3B1470), Color(0xFF171023)]
                : const [BizColors.violetSoft, Color(0xFFB79CFF), Color(0xFFFCF8FF)],
          ),
        ),
        child: SafeArea(
          child: ListView(
            key: const Key('order-accepted-screen'),
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.lg),
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  key: const Key('accepted-close'),
                  tooltip: s['close'],
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white, size: 28),
                ),
              ),
              const SizedBox(height: ZSpace.md),
              const Center(child: _AcceptedSeal()),
              const SizedBox(height: ZSpace.md),
              Text(
                s['acceptedTitle'],
                key: const Key('accepted-title'),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: ZSpace.sm),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZSpace.xl),
                child: Text(
                  s['acceptedBody'].replaceAll('{number}', order.orderNumber),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(color: colors.ink, fontSize: 17, height: 1.5),
                ),
              ),
              const SizedBox(height: ZSpace.lg),
              ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Icon(Icons.plumbing_outlined, color: BizColors.brand, size: 28),
                        ),
                        const SizedBox(width: ZSpace.md),
                        Expanded(
                          child: Text(
                            order.serviceTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (price != null)
                          Text(
                            price,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                          ),
                      ],
                    ),
                    const SizedBox(height: ZSpace.md),
                    Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
                    const SizedBox(height: ZSpace.sm),
                    Row(
                      children: [
                        const Icon(Icons.calendar_month_outlined, color: BizColors.brand, size: 22),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(child: Text(formatSlotRange(s, order.slot, order.slotMinutes), style: theme.textTheme.bodyLarge)),
                      ],
                    ),
                    _rowDivider(colors),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, color: BizColors.brand, size: 22),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(child: Text(orderAddress(Strings.of(context), order), style: theme.textTheme.bodyLarge)),
                      ],
                    ),
                    OrderMapActions(order: order),
                    if (order.customerName != null) ...[
                      _rowDivider(colors),
                      Row(
                        children: [
                          const Icon(Icons.person_outline, color: BizColors.brand, size: 22),
                          const SizedBox(width: ZSpace.sm),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                style: theme.textTheme.bodyLarge,
                                children: [
                                  TextSpan(text: '${s['customer']}: '),
                                  TextSpan(
                                    text: order.customerName!,
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (onCall != null)
                            IconButton(
                              key: const Key('accepted-call'),
                              tooltip: s['callCustomer'],
                              onPressed: onCall,
                              icon: const Icon(Icons.call_outlined, color: BizColors.brand),
                              style: IconButton.styleFrom(
                                backgroundColor: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
                                shape: const CircleBorder(),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.xl),
              FilledButton.icon(
                key: const Key('accepted-assign'),
                onPressed: () async {
                  Navigator.of(context).pop();
                  await onAssign();
                },
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
                icon: const Icon(Icons.person_add_outlined),
                label: Text(s['assignExecutor']),
              ),
              const SizedBox(height: ZSpace.sm),
              OutlinedButton(
                key: const Key('accepted-to-order'),
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
                child: Text(s['toOrder']),
              ),
            ],
          ),
        ),
      ),
    ));
  }
}

Widget _rowDivider(ZangarColors colors) => Padding(
  padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
  child: Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
);

/// Ref 20 emblem: green scalloped seal with a white check and confetti
/// triangles, drawn (no image asset exists for it).
class _AcceptedSeal extends StatelessWidget {
  const _AcceptedSeal();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 210,
    height: 124,
    child: CustomPaint(painter: _SealPainter()),
  );
}

class _SealPainter extends CustomPainter {
  const _SealPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.height / 2 * 0.86;
    // Scalloped seal: 12 bumps around the circle.
    final seal = Path();
    const bumps = 10;
    for (var i = 0; i < bumps; i++) {
      final a0 = (i / bumps) * 2 * math.pi;
      final a1 = ((i + 1) / bumps) * 2 * math.pi;
      final amid = (a0 + a1) / 2;
      final p0 = center + Offset(math.cos(a0) * radius, math.sin(a0) * radius);
      final p1 = center + Offset(math.cos(a1) * radius, math.sin(a1) * radius);
      final pc = center + Offset(math.cos(amid) * radius * 1.22, math.sin(amid) * radius * 1.22);
      if (i == 0) {
        seal.moveTo(p0.dx, p0.dy);
      } else {
        seal.lineTo(p0.dx, p0.dy);
      }
      seal.quadraticBezierTo(pc.dx, pc.dy, p1.dx, p1.dy);
    }
    seal.close();
    final shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: const [Color(0xFF4ADE80), BizColors.successStrong],
    ).createShader(Rect.fromCircle(center: center, radius: radius * 1.12));
    canvas.drawPath(
      seal,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.fill,
    );
    // Confetti triangles around the seal (mock positions, relative).
    void tri(List<Offset> pts, Color c) {
      final p = Path()..moveTo(pts[0].dx, pts[0].dy);
      for (final q in pts.skip(1)) {
        p.lineTo(q.dx, q.dy);
      }
      p.close();
      canvas.drawPath(p, Paint()..color = c);
    }

    final w = size.width, h = size.height;
    tri([Offset(w * 0.07, h * 0.38), Offset(w * 0.12, h * 0.33), Offset(w * 0.10, h * 0.45)], BizColors.infoStrong);
    tri([Offset(w * 0.04, h * 0.55), Offset(w * 0.10, h * 0.52), Offset(w * 0.08, h * 0.62)], const Color(0xFFFACC15));
    tri([Offset(w * 0.09, h * 0.72), Offset(w * 0.14, h * 0.68), Offset(w * 0.13, h * 0.78)], BizColors.infoStrong);
    tri([Offset(w * 0.88, h * 0.30), Offset(w * 0.93, h * 0.36), Offset(w * 0.87, h * 0.38)], BizColors.infoStrong);
    tri([Offset(w * 0.92, h * 0.42), Offset(w * 0.98, h * 0.46), Offset(w * 0.92, h * 0.52)], const Color(0xFFFACC15));
    tri([Offset(w * 0.89, h * 0.58), Offset(w * 0.94, h * 0.56), Offset(w * 0.93, h * 0.64)], BizColors.violetSoft);
    // White check.
    final check = Path()
      ..moveTo(center.dx - radius * 0.38, center.dy + radius * 0.02)
      ..lineTo(center.dx - radius * 0.10, center.dy + radius * 0.32)
      ..lineTo(center.dx + radius * 0.42, center.dy - radius * 0.30);
    canvas.drawPath(
      check,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.16
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
