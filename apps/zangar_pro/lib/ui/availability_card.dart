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
    final z = ZangarColors.of(context);
    return ZCard(
      key: const Key('availability-card'),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _available ? s['availableForOrders'] : s['takeBreak'],
                  style: t.titleMedium,
                ),
                Text(
                  _available ? s['availableOn'] : s['availableOff'],
                  style: t.bodyMedium?.copyWith(color: z.muted),
                ),
              ],
            ),
          ),
          Switch(
            key: const Key('availability-switch'),
            value: _available,
            onChanged: _busy ? null : _toggle,
          ),
        ],
      ),
    );
  }
}
