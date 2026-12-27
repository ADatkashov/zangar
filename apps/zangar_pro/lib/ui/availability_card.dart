import 'package:material_ui/material_ui.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'strings.dart';
import 'pro_palette.dart';

/// The specialist's own availability switch (the corporate schedule stays with the company).
/// Optimistic locally, rolled back when the server refuses.
class AvailabilityCard extends StatefulWidget {
  const AvailabilityCard({
    super.key,
    required this.api,
    required this.initialAvailable,
    required this.onChanged,
    this.onOpenSettings,
  });
  final VoidCallback? onOpenSettings;
  final JobsApi api;
  final bool initialAvailable;
  final ValueChanged<ProMe> onChanged;

  @override
  State<AvailabilityCard> createState() => _AvailabilityCardState();
}

class _AvailabilityCardState extends State<AvailabilityCard> {
  late bool _available = widget.initialAvailable;
  bool _busy = false;

  @override
  void didUpdateWidget(AvailabilityCard old) {
    super.didUpdateWidget(old);
    if (old.initialAvailable != widget.initialAvailable && !_busy) {
      _available = widget.initialAvailable;
    }
  }

  Future<void> _toggle(bool value) async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _available = value;
    });
    try {
      final me = await widget.api.setAvailability(value);
      if (!mounted) return;
      setState(() {
        _available = me.available;
        _busy = false;
      });
      widget.onChanged(me);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _available = !value;
        _busy = false;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s['availabilityFailed'])));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    // Reference 10: one big status card — emerald gradient while available for new jobs,
    // muted slate on a break. White text throughout; the switch stays a real Switch.
    return ClipRRect(
      key: const Key('availability-card'),
      borderRadius: BorderRadius.circular(24),
      child: CustomPaint(
        painter: _WavePainter(_available),
        child: Container(
          constraints: const BoxConstraints(minHeight: 85),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _available
                  ? const [
                      Color(0xFF08805A),
                      Color(0xFF0A8160),
                      Color(0xFF087552),
                    ]
                  : const [
                      Color(0xFF64748B),
                      Color(0xFF475569),
                      Color(0xFF334155),
                    ],
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _available
                              ? ProPalette.emeraldBright
                              : const Color(0xFF64748B),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: InkWell(
                    key: const Key('availability-open'),
                    onTap: widget.onOpenSettings,
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _available ? s['availableForOrders'] : s['takeBreak'],
                        style: t.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 17.5,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _available ? s['availableOn'] : s['availableOff'],
                        style: t.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.95),
                          fontSize: 13.5,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                  ),
                ),
                const SizedBox(width: 8),
                // the reference switch is ~74x44dp: the Material 52x32 control scaled 1.4 (layout box kept)
                SizedBox(
                  width: 76,
                  height: 46,
                  child: Center(
                    child: Transform.scale(
                      scale: 1.4,
                      child: Semantics(
                        label: s['availableForOrders'],
                        child: Switch(
                        key: const Key('availability-switch'),
                        value: _available,
                        onChanged: _busy ? null : _toggle,
                        thumbColor: const WidgetStatePropertyAll(Colors.white),
                        trackColor: WidgetStatePropertyAll(
                          _available
                              ? ProPalette.switchTrack
                              : Colors.white.withValues(alpha: 0.35),
                        ),
                        trackOutlineColor: const WidgetStatePropertyAll(
                          Colors.transparent,
                        ),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Soft diagonal highlight bands of the reference card (lower right).
class _WavePainter extends CustomPainter {
  _WavePainter(this.on);
  final bool on;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white.withValues(alpha: on ? 0.13 : 0.06);
    final w = size.width;
    final h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.55, h)
        ..cubicTo(w * 0.7, h * 0.55, w * 0.85, h * 0.7, w, h * 0.35)
        ..lineTo(w, h)
        ..close(),
      p,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.78, h)
        ..cubicTo(w * 0.86, h * 0.75, w * 0.93, h * 0.85, w, h * 0.62)
        ..lineTo(w, h)
        ..close(),
      p,
    );
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.on != on;
}
