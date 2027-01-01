import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_v31.dart';

/// A row of a closed order that opens its content in place.
class ClosedOrderRow extends StatelessWidget {
  const ClosedOrderRow({super.key, required this.icon, required this.label, required this.open, required this.onTap});
  final IconData icon;
  final String label;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            OrderIconTile(icon),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: ZV31Text.subtitle.copyWith(color: z.ink))),
            Icon(open ? Icons.expand_more : Icons.chevron_right, color: z.inkMuted),
          ]),
        ),
      ),
    );
  }
}
