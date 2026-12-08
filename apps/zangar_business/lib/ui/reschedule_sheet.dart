import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'strings.dart';

/// Lets the partner pick a new day and slot from the server's grid. Returns the wire value of the chosen slot, or null.
Future<String?> pickSlot(BuildContext context, OrdersApi api, Order order) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SlotSheet(api: api, order: order),
  );
}

class _SlotSheet extends StatefulWidget {
  const _SlotSheet({required this.api, required this.order});
  final OrdersApi api;
  final Order order;

  @override
  State<_SlotSheet> createState() => _SlotSheetState();
}

class _SlotSheetState extends State<_SlotSheet> {
  late final DateTime _today = DateTime.now();
  late DateTime _day = DateTime(_today.year, _today.month, _today.day);
  List<OrderSlot>? _slots;
  bool _failed = false;
  String? _chosen;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final day = _day;
    setState(() {
      _slots = null;
      _failed = false;
      _chosen = null;
    });
    try {
      final r = await widget.api.slots(widget.order.serviceId, day);
      if (mounted && day == _day) setState(() => _slots = r);
    } catch (_) {
      if (mounted && day == _day) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final days = [for (var i = 0; i < 14; i++) DateTime(_today.year, _today.month, _today.day + i)];
    final slots = _slots;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s['rescheduleTitle'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          SizedBox(
            height: 48,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final d in days)
                Padding(
                  padding: const EdgeInsets.only(right: ZSpace.xs),
                  child: ChoiceChip(
                    key: Key('day-${d.month}-${d.day}'),
                    label: Text('${d.day} ${formatWhen(s.lang, d).split(',').first.split(' ').last}'),
                    selected: d == _day,
                    onSelected: (_) {
                      setState(() => _day = d);
                      _load();
                    },
                  ),
                ),
            ]),
          ),
          const SizedBox(height: ZSpace.md),
          if (_failed) ...[
            Text(s['slotsFailed'], key: const Key('slots-failed'), style: t.bodyMedium?.copyWith(color: z.danger)),
            TextButton(onPressed: _load, child: Text(s['retry'])),
          ] else if (slots == null)
            const ZSkeleton(key: Key('slots-loading'), height: 96)
          else if (!slots.any((x) => x.available))
            Text(s['slotsNone'], key: const Key('slots-none'), style: t.bodyMedium?.copyWith(color: z.muted))
          else
            Wrap(spacing: ZSpace.xs, runSpacing: ZSpace.xs, children: [
              for (final x in slots)
                ChoiceChip(
                  key: Key('slot-${x.start}'),
                  label: Text('${x.at.hour.toString().padLeft(2, '0')}:${x.at.minute.toString().padLeft(2, '0')}'),
                  selected: _chosen == x.start,
                  onSelected: x.available ? (_) => setState(() => _chosen = x.start) : null,
                ),
            ]),
          const SizedBox(height: ZSpace.md),
          FilledButton(
            key: const Key('reschedule-confirm'),
            onPressed: _chosen == null ? null : () => Navigator.pop(context, _chosen),
            child: Text(s['rescheduleConfirm']),
          ),
        ]),
      ),
    );
  }
}
