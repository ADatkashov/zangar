import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'phone_parts.dart';

/// The phone composition of a marketing list (Figma 9630:426787, 9630:427459): the create button, then flat rows.
class MktPhoneList<T> {
  const MktPhoneList({required this.row, this.createKey, this.createLabel = '', this.onCreate});

  /// One flat row of the list.
  final Widget Function(BuildContext context, T row) row;

  /// The create button; [onCreate] null leaves it out.
  final Key? createKey;
  final String createLabel;
  final VoidCallback? onCreate;

  Widget? get createButton => onCreate == null ? null : PhoneButton(createLabel, buttonKey: createKey, onPressed: onCreate);
}

/// The top of the list: the create button. The frames draw no search or filters on a phone.
class PhoneListHead extends StatelessWidget {
  const PhoneListHead({super.key, required this.create});
  final Widget create;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 8), child: create);
}

/// `V3/ListRow`: the name, one muted line and the chevron when the row opens.
class PhoneListRow extends StatelessWidget {
  const PhoneListRow({super.key, required this.title, required this.lines, this.onTap});
  final String title;
  final List<String> lines;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 66),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 2,
                  children: [
                    Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                    for (final line in lines) Text(line, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                  ],
                ),
              ),
              if (onTap != null) ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}
