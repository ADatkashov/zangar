import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_widgets.dart';
import '../ui/strings.dart';

/// Not found and failed states of a thread.
class ThreadPlaceholder extends StatelessWidget {
  const ThreadPlaceholder({
    super.key,
    required this.icon,
    required this.text,
    required this.textKey,
    this.onRetry,
  });
  final IconData icon;
  final String text;
  final Key textKey;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(u(60)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: c.hint, size: u(120)),
            SizedBox(height: u(20)),
            Text(
              text,
              key: textKey,
              textAlign: TextAlign.center,
              style: zHomeText(
                size: u(38),
                weight: FontWeight.w800,
                color: c.ink,
              ),
            ),
            if (onRetry != null) ...[
              SizedBox(height: u(24)),
              GradientPill(
                key: const Key('thread-retry'),
                label: s['retry'],
                compact: true,
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
