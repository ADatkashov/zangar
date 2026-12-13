import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'strings.dart';

/// The specialist's own availability switch (the corporate schedule stays with the company).
/// Optimistic locally, rolled back when the server refuses.
class AvailabilityCard extends StatefulWidget {
  const AvailabilityCard({
    super.key,
    required this.api,
    required this.initialAvailable,
    required this.onChanged,
  });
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
    return Container(
      key: const Key('availability-card'),
      padding: const EdgeInsets.all(ZSpace.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _available
              ? const [Color(0xFF059669), Color(0xFF047857), Color(0xFF065F46)]
              : const [Color(0xFF64748B), Color(0xFF475569), Color(0xFF334155)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: Center(
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: _available ? const Color(0xFF059669) : const Color(0xFF64748B),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _available ? s['availableForOrders'] : s['takeBreak'],
                  style: t.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  _available ? s['availableOn'] : s['availableOff'],
                  style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                ),
              ],
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Switch(
            key: const Key('availability-switch'),
            value: _available,
            onChanged: _busy ? null : _toggle,
            thumbColor: const WidgetStatePropertyAll(Colors.white),
            trackColor: WidgetStatePropertyAll(
              _available ? const Color(0xFF34D399) : Colors.white.withValues(alpha: 0.35),
            ),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          ),
        ],
        ),
      ),
    );
  }
}
