import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_text.dart';

/// Status pill of a salon visit (the words carry the meaning, not only the colour).
class BeautyStatus extends StatelessWidget {
  const BeautyStatus({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (Color fg, Color bg) = switch (status) {
      'completed' => (dark ? const Color(0xFF4ADE80) : const Color(0xFF15803D), dark ? const Color(0xFF133124) : const Color(0xFFE8F8EE)),
      'cancelled' || 'declined' || 'no_show' => (c.badge, c.tile),
      _ => (c.accent, c.accentSoft),
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: u(18), vertical: u(8)),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(u(24))),
      child: Text(statusLabelOf(s, status), style: zHomeText(size: u(23), weight: FontWeight.w800, color: fg)),
    );
  }
}
