import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'orders_controller.dart';
import 'orders_widgets.dart';

/// Loading, not found and failed states of the order history.
class HistoryPlaceholder extends StatelessWidget {
  const HistoryPlaceholder({super.key, required this.ctl});
  final OrderDetailController ctl;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    if (ctl.loading) return Center(key: const Key('history-loading'), child: Semantics(label: s['rvSending'], child: const CircularProgressIndicator()));
    return Center(
      child: Padding(
        padding: EdgeInsets.all(u(60)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(ctl.notFound ? Icons.search_off_rounded : Icons.cloud_off_rounded, color: c.hint, size: u(120)),
          SizedBox(height: u(20)),
          Text(ctl.notFound ? s['orHNotFound'] : s['orHLoadFailed'], key: const Key('history-error'), textAlign: TextAlign.center, style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.ink)),
          if (!ctl.notFound) ...[SizedBox(height: u(24)), GradientPill(key: const Key('history-retry'), label: s['retry'], compact: true, onPressed: ctl.load)],
        ]),
      ),
    );
  }
}
