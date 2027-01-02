import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../strings.dart';

/// Red counter of unread messages.
class UnreadBadge extends StatelessWidget {
  const UnreadBadge({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Semantics(
      label: ChatStrings.of(context).unread(count),
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: BoxDecoration(color: z.danger, borderRadius: BorderRadius.circular(12)),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            count > 99 ? '99+' : '$count',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: z.onDanger),
          ),
        ),
      ),
    );
  }
}
