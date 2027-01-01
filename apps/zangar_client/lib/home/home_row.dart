import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/text_fit.dart';

/// The flat `V3/ListRow` of the scrolled Home (127:102892): leading picture, title, a line under it, chevron.
/// The shared row takes only a plain subtitle, and these lines carry a star or a struck-through price.
class HomeRow extends StatelessWidget {
  const HomeRow({super.key, required this.leading, required this.title, required this.onTap, this.subtitle, this.trailing, this.minHeight = 66});

  final Widget leading;
  final String title;
  final Widget? subtitle;
  final String? trailing;
  final VoidCallback onTap;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: LayoutBuilder(builder: (context, box) {
              final action = trailing;
              final actionStyle = ZV31Text.bodyStrong.copyWith(color: z.ink);
              // 96: the leading tile, the chevron and the gaps around them.
              final beside = action == null || wordsFit(context, [title], ZV31Text.subtitle, box.maxWidth - 96 - lineWidth(context, action, actionStyle));
              return Row(children: [
                leading,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, spacing: 2, children: [
                    Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                    ?subtitle,
                    if (!beside) Text(action, style: actionStyle),
                  ]),
                ),
                if (action != null && beside) ...[const SizedBox(width: 12), Text(action, style: actionStyle)],
                const SizedBox(width: 12),
                ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}
