import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../phone_queue.dart' show QueueMoreChip;
import 'phone_parts.dart';

/// The phone composition of a marketing list (Figma 9630:426787, 9630:427459): the create button, then flat rows.
class MktPhoneList<T> {
  const MktPhoneList({required this.row, this.createKey, this.createLabel = '', this.onCreate, this.filters, this.filtered = false});

  /// One flat row of the list.
  final Widget Function(BuildContext context, T row) row;

  /// The create button; [onCreate] null leaves it out.
  final Key? createKey;
  final String createLabel;
  final VoidCallback? onCreate;

  /// The owner's filters, drawn in the sheet; `rebuild` redraws the sheet after one changed.
  final List<Widget> Function(VoidCallback rebuild)? filters;

  /// One of the owner's filters narrows the list.
  final bool filtered;

  Widget? get createButton => onCreate == null ? null : PhoneButton(createLabel, buttonKey: createKey, onPressed: onCreate);
}

/// The top of the list: the create button and the chip that opens search and filters, which the frames do not draw.
class PhoneListHead extends StatelessWidget {
  const PhoneListHead({super.key, required this.create, required this.moreKey, required this.active, required this.onMore});
  final Widget? create;
  final Key moreKey;
  final bool active;
  /// Null: the frame draws no filter chip.
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 4, onMore == null ? 20 : 14, 8),
    child: Row(spacing: 6, children: [
      Expanded(child: create ?? const SizedBox.shrink()),
      if (onMore != null) QueueMoreChip(key: moreKey, active: active, onTap: onMore!),
    ]),
  );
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
          child: Row(spacing: 12, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, spacing: 2, children: [
                Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                for (final line in lines) Text(line, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ]),
            ),
            if (onTap != null) ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
          ]),
        ),
      ),
    );
  }
}
