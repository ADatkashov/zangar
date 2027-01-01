import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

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
    this.caption,
    this.compact = false,
  });

  /// The one-line V3.1 form of the Today screen: the state word and the switch.
  final bool compact;

  /// Who and where, under the state line.
  final Widget? caption;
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['availabilityFailed'])));
    }
  }

  Widget _compact(BuildContext context, Strings s) {
    final z = ZangarColors.of(context);
    return Row(
      key: const Key('availability-card'),
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Flexible(
          child: InkWell(
            key: const Key('availability-open'),
            onTap: widget.onOpenSettings,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                widthFactor: 1,
                child: Text(
                  s[_available ? 'todayOnline' : 'todayBreak'],
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: z.ink),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          label: s['availableForOrders'],
          child: Switch(key: const Key('availability-switch'), value: _available, onChanged: _busy ? null : _toggle),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (widget.compact) return _compact(context, s);
    const white = Colors.white;
    final soft = TextStyle(fontSize: 12.5, height: 1.3, color: white.withValues(alpha: 0.95));
    final toggle = Semantics(
      label: s['availableForOrders'],
      child: Switch(
        key: const Key('availability-switch'),
        value: _available,
        onChanged: _busy ? null : _toggle,
        thumbColor: const WidgetStatePropertyAll(white),
        trackColor: WidgetStatePropertyAll(_available ? ProPalette.switchTrack : white.withValues(alpha: 0.35)),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    );
    return ClipRRect(
      key: const Key('availability-card'),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.bottomRight,
            colors: _available
                ? const [Color(0xFF115B46), Color(0xFF167550), Color(0xFF177A55)]
                : const [Color(0xFF291962), Color(0xFF5639B2), Color(0xFF7251D1)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -48,
              bottom: -95,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(width: 28, color: white.withValues(alpha: 0.07)),
                ),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 14, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const ExcludeSemantics(child: Icon(Icons.person_outline, color: white, size: 24)),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            s[_available ? 'onTheLine' : 'takeBreak'],
                            style: const TextStyle(color: white, fontSize: 14.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                        toggle,
                      ],
                    ),
                    InkWell(
                      key: const Key('availability-open'),
                      onTap: widget.onOpenSettings,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s[_available ? 'readyToWork' : 'availableForOrders'],
                            style: const TextStyle(
                              fontFamily: zV31FontFamily,
                              color: white,
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(s[_available ? 'availableOn' : 'availableOff'], style: soft),
                          if (widget.caption != null) ...[
                            const SizedBox(height: 6),
                            DefaultTextStyle.merge(style: soft, child: widget.caption!),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
