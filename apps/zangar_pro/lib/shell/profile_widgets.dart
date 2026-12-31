import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/pro_v31.dart';

/// `V3/ListRow` of the profile screens: icon tile, title, optional subtitle and a value on the right. The shared row does
/// not wrap its value, so a value that does not fit beside the title (narrow screen, large text) moves under it.
class ProfileMenuRow extends StatelessWidget {
  const ProfileMenuRow({super.key, required this.icon, required this.label, this.subtitle, this.value, this.onTap});

  final IconData icon;
  final String label;
  final String? subtitle;
  final String? value;
  final VoidCallback? onTap;

  /// Width of the row's fixed parts: icon tile, gaps and chevron.
  static const _fixed = 96.0;

  bool _fits(BuildContext context, double width) {
    final value = this.value;
    if (value == null) return false;
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final result = painter.width;
      painter.dispose();
      return result;
    }

    return _fixed + measure(label, ZV31Text.bodyStrong) + measure(value, ZV31Text.bodyStrong) <= width;
  }

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Semantics(
      button: onTap != null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ProV31(
          child: LayoutBuilder(
            builder: (context, box) {
              final beside = _fits(context, box.maxWidth);
              final under = [?subtitle, if (!beside) ?value].join(' · ');
              return ZV31ListRow(
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: z.skeleton, borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 20, color: z.ink),
                ),
                title: label,
                subtitle: under.isEmpty ? null : under,
                trailing: beside ? value : null,
                onTap: onTap,
                showChevron: onTap != null,
              );
            },
          ),
        ),
      ),
    );
  }
}
