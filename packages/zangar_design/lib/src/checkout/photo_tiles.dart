import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

/// Side of a photo tile in reference pixels (four fit in a row).
const double _photoTile = 186;

/// A picked photo: preview, a remove button, and the upload state (progress, failure with retry).
/// [tileWidth]/[tileHeight] are in reference pixels: the checkout reference shows landscape tiles
/// (210x150, measured on ref 04) while the review reference keeps square ones (the default).
class ZPhotoTile extends StatelessWidget {
  const ZPhotoTile({
    super.key,
    required this.image,
    required this.onRemove,
    required this.removeLabel,
    this.uploading = false,
    this.failed = false,
    this.onRetry,
    this.retryLabel = '',
    this.tileWidth = _photoTile,
    this.tileHeight = _photoTile,
  });
  final Widget image;
  final VoidCallback? onRemove;
  final String removeLabel;
  final bool uploading;
  final bool failed;
  final VoidCallback? onRetry;
  final String retryLabel;
  final double tileWidth;
  final double tileHeight;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return SizedBox(
      width: u(tileWidth),
      height: u(tileHeight),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(u(24)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            image,
            if (uploading)
              ColoredBox(
                color: Colors.black38,
                child: Center(
                  child: SizedBox(
                    width: u(48),
                    height: u(48),
                    child: const CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            if (failed)
              Positioned.fill(
                child: Semantics(
                  button: true,
                  label: retryLabel,
                  child: InkWell(
                    key: const Key('photo-retry'),
                    onTap: onRetry,
                    child: ColoredBox(
                      color: Colors.black54,
                      child: Center(
                        child: Icon(
                          Icons.refresh_rounded,
                          size: u(56),
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              top: u(8),
              right: u(8),
              child: Semantics(
                button: true,
                label: removeLabel,
                child: InkWell(
                  key: const Key('photo-remove'),
                  customBorder: const CircleBorder(),
                  onTap: onRemove,
                  child: Container(
                    width: u(46),
                    height: u(46),
                    decoration: BoxDecoration(
                      color: c.card,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.close_rounded, size: u(30), color: c.ink),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dashed "add photo" tile. [tileWidth]/[tileHeight] mirror [ZPhotoTile] (reference pixels).
class ZAddPhotoTile extends StatelessWidget {
  const ZAddPhotoTile({
    super.key,
    required this.label,
    required this.onTap,
    this.tileWidth = _photoTile,
    this.tileHeight = _photoTile,
  });
  final String label;
  final VoidCallback? onTap;
  final double tileWidth;
  final double tileHeight;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return SizedBox(
      width: u(tileWidth),
      height: u(tileHeight),
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        child: CustomPaint(
          painter: _DashedRRect(
            color: c.dotIdle,
            radius: u(24),
            stroke: u(2.4),
          ),
          child: InkWell(
            key: const Key('add-photo'),
            borderRadius: BorderRadius.circular(u(24)),
            onTap: onTap,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: u(tileWidth - 16)),
                  child: Padding(
                    padding: EdgeInsets.all(u(8)),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_rounded,
                          size: u(62),
                          color: onTap == null ? c.dotIdle : c.accent,
                        ),
                        SizedBox(height: u(4)),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: zHomeText(
                            size: u(24),
                            weight: FontWeight.w600,
                            color: onTap == null ? c.hint : c.ink,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRRect extends CustomPainter {
  _DashedRRect({
    required this.color,
    required this.radius,
    required this.stroke,
  });
  final Color color;
  final double radius, stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    const dash = 9.0, gap = 7.0;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + dash, m.length)), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) =>
      old.color != color || old.radius != radius || old.stroke != stroke;
}
