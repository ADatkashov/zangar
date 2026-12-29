import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_kit.dart';
import 'strings.dart';

/// Design V2 «Ход работы»: the six steps of an order, each timed by the server event that reached it.
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.order, required this.events});
  final Order order;
  final List<OrderEvent> events;

  static const _steps = ['pending', 'confirmed', 'en_route', 'arrived', 'in_progress', 'completed'];

  /// The step the order stands on.
  int get _current => switch (order.status) {
        OrderStatus.pending || OrderStatus.declined || OrderStatus.cancelled => 0,
        OrderStatus.confirmed || OrderStatus.assigned || OrderStatus.accepted => 1,
        OrderStatus.enRoute => 2,
        OrderStatus.arrived => 3,
        OrderStatus.inProgress => 4,
        OrderStatus.completed => 5,
      };

  String? _time(int step) {
    final at = step == 0
        ? events.firstOrNull?.at
        : events.where((e) => e.toStatus == _steps[step]).firstOrNull?.at;
    return at == null ? null : '${'${at.hour}'.padLeft(2, '0')}:${'${at.minute}'.padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final current = _current;
    final done = order.status == OrderStatus.completed;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(s['v2Progress']),
      const SizedBox(height: ZSpace.sm),
      BizCard(
        key: const Key('order-timeline'),
        child: Column(children: [
          for (var i = 0; i < _steps.length; i++)
            Semantics(
              selected: i == current,
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Column(children: [
                    SizedBox.square(
                      dimension: 24,
                      child: DecoratedBox(
                        decoration: BoxDecoration(shape: BoxShape.circle, color: i <= current ? scheme.primary : z.primaryContainer),
                        child: Center(
                          child: i < current || done
                              ? Icon(Icons.check, size: 14, color: scheme.onPrimary)
                              : MediaQuery.withNoTextScaling(
                                  child: Text('${i + 1}',
                                      style: TextStyle(
                                          fontSize: 12, fontWeight: FontWeight.w800, color: i == current ? scheme.onPrimary : z.muted))),
                        ),
                      ),
                    ),
                    if (i < _steps.length - 1) Expanded(child: ColoredBox(color: i < current ? scheme.primary : z.outline, child: const SizedBox(width: 2))),
                  ]),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s['v2Step$i'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                        Text(
                          [
                            if (i == current && !done) s['v2StepNow'],
                            if (i > current) s['v2StepWaiting'],
                            if (i <= current) ?_time(i),
                          ].join(' · '),
                          style: t.bodySmall?.copyWith(color: z.muted),
                        ),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }
}
