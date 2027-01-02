import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';
import 'v31_icons.dart';
import 'v31_theme.dart';

class ZV31MenuItem<T> {
  const ZV31MenuItem({required this.value, required this.label, this.key});

  final T value;
  final String label;

  /// Key of the menu row, for tests.
  final Key? key;
}

/// `V3.1/Menu`: a dropdown under the button made by [trigger]. Arrows move, Enter selects, Esc closes.
class ZV31Menu<T> extends StatelessWidget {
  const ZV31Menu({super.key, required this.items, this.selected, required this.onSelected, required this.trigger});

  final List<ZV31MenuItem<T>> items;
  final T? selected;
  final ValueChanged<T> onSelected;

  /// Builds the button; call `toggle` from its tap.
  final Widget Function(BuildContext context, VoidCallback toggle) trigger;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(z.surface),
        elevation: const WidgetStatePropertyAll(8),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 4)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(z.radiusControl),
            side: BorderSide(color: z.divider),
          ),
        ),
      ),
      menuChildren: [
        for (final item in items)
          Semantics(
            selected: item.value == selected,
            child: MenuItemButton(
              key: item.key,
              style: MenuItemButton.styleFrom(
                minimumSize: const Size(240, 48),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                backgroundColor: item.value == selected ? z.primarySoft : null,
                foregroundColor: item.value == selected ? z.onPrimarySoft : z.ink,
                textStyle: ZV31Text.body,
              ),
              trailingIcon: item.value == selected ? ZV31Icon(ZV31Glyph.check, size: 20, color: z.onPrimarySoft) : null,
              onPressed: () => onSelected(item.value),
              child: Text(item.label),
            ),
          ),
      ],
      builder: (context, controller, _) => Semantics(
        expanded: controller.isOpen,
        child: trigger(context, () => controller.isOpen ? controller.close() : controller.open()),
      ),
    );
  }
}

/// `V3/SidePanel`: a 420 px detail panel. [child] scrolls on its own. [onClose] adds a close button, labelled
/// [closeLabel]. [footer] stays at the bottom.
class ZV31SidePanel extends StatelessWidget {
  const ZV31SidePanel({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
    this.onClose,
    this.closeLabel,
    this.footer,
    this.width = 420,
  }) : assert(onClose == null || closeLabel != null);

  final String title;
  final String? subtitle;
  final Widget child;
  final VoidCallback? onClose;
  final String? closeLabel;
  final Widget? footer;

  /// 420 in the frame; narrower when the panel is a column beside a list.
  final double width;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Material(
      color: z.surface,
      shape: Border(left: BorderSide(color: z.divider)),
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: ZV31Text.title.copyWith(color: z.ink)),
                    ),
                  ),
                  if (onClose != null)
                    IconButton(
                      tooltip: closeLabel,
                      onPressed: onClose,
                      icon: ZV31Icon(ZV31Glyph.close, size: 24, color: z.ink),
                    ),
                ],
              ),
              if (subtitle != null) Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              Expanded(child: child),
              ?footer,
            ],
          ),
        ),
      ),
    );
  }
}

/// `V3.1/SidePanelOverlay`: opens [builder] at the right edge over a 40 % scrim. Esc and the scrim close it.
Future<T?> showZV31SidePanel<T>(BuildContext context, {required WidgetBuilder builder, required String barrierLabel}) =>
    showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: barrierLabel,
      barrierColor: const Color(0x66121116),
      pageBuilder: (context, _, _) => SafeArea(
        child: Align(
          alignment: Alignment.centerRight,
          child: Semantics(scopesRoute: true, explicitChildNodes: true, child: builder(context)),
        ),
      ),
    );

enum ZV31CellType { head, text, twoLine, action }

/// `V3/TableCell`: text cells of a desktop table. Status and checkbox cells hold `ZV31StatusTag` and `Checkbox`.
class ZV31TableCell extends StatelessWidget {
  const ZV31TableCell(this.text, {super.key, this.type = ZV31CellType.text, this.sub, this.onTap})
    : assert(sub == null || type == ZV31CellType.twoLine);

  final String text;
  final String? sub;
  final ZV31CellType type;

  /// The action of an [ZV31CellType.action] cell.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final style = switch (type) {
      ZV31CellType.head => ZV31Text.microStrong.copyWith(color: z.inkMuted),
      ZV31CellType.text => ZV31Text.body.copyWith(color: z.ink),
      ZV31CellType.twoLine => ZV31Text.bodyStrong.copyWith(color: z.ink),
      ZV31CellType.action => ZV31Text.label.copyWith(color: z.primary),
    };
    final cell = ConstrainedBox(
      constraints: BoxConstraints(minHeight: type == ZV31CellType.head ? 40 : 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text, style: style),
            if (sub != null) Text(sub!, style: ZV31Text.micro.copyWith(color: z.inkMuted)),
          ],
        ),
      ),
    );
    if (type != ZV31CellType.action) return cell;
    return Semantics(
      button: true,
      child: InkWell(onTap: onTap, child: cell),
    );
  }
}
