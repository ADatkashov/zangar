import 'package:material_ui/material_ui.dart';

import 'v31_icons.dart';
import 'v31_theme.dart';

enum ZV31ButtonStyle { primary, secondary, tonal, text, danger }

/// `V3/Button`: size L is 56 px (bottom zone), M is 48 px (inside cards). [loading] keeps the style's colours,
/// shows a spinner and ignores taps. A null [onPressed] disables it.
class ZV31Button extends StatelessWidget {
  const ZV31Button({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = ZV31ButtonStyle.primary,
    this.medium = false,
    this.icon,
    this.loading = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final ZV31ButtonStyle style;
  final bool medium;
  final ZV31Glyph? icon;
  final bool loading;

  /// Fill the width of the parent.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final (Color? fill, Color ink) = switch (style) {
      ZV31ButtonStyle.primary => (z.primary, z.onPrimary),
      ZV31ButtonStyle.secondary => (null, z.ink),
      ZV31ButtonStyle.tonal => (z.primarySoft, z.onPrimarySoft),
      ZV31ButtonStyle.text => (null, z.primary),
      ZV31ButtonStyle.danger => (z.dangerBg, z.dangerFg),
    };
    final disabled = onPressed == null && !loading;
    final outlined = style == ZV31ButtonStyle.secondary;
    final foreground = disabled ? z.disabledInk : ink;
    final height = Size(48, medium ? 48 : 56);
    final button = FilledButton(
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(height),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 20, vertical: 8)),
        backgroundColor: WidgetStatePropertyAll(
          disabled && fill != null ? z.disabledBg : fill ?? z.surface.withValues(alpha: 0),
        ),
        foregroundColor: WidgetStatePropertyAll(foreground),
        overlayColor: WidgetStatePropertyAll(ink.withValues(alpha: 0.12)),
        side: outlined
            ? WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.focused)
                    ? BorderSide(color: z.primary, width: 2)
                    : BorderSide(color: disabled ? z.disabledBg : z.controlBorder),
              )
            : WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.focused) ? BorderSide(color: z.primary, width: 2) : BorderSide.none,
              ),
      ),
      onPressed: loading ? null : onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          if (loading)
            SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: foreground))
          else if (icon != null)
            ZV31Icon(icon!, size: 20, color: foreground),
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// The bottom zone of a screen: the primary action and, under it, an optional second one. Use it as
/// `Scaffold.bottomNavigationBar` or as the last child of a column; it rides above the system inset.
class ZV31ActionBar extends StatelessWidget {
  const ZV31ActionBar({super.key, required this.primary, this.secondary});

  final Widget primary;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: z.surface, boxShadow: ZV31.dockShadow),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [primary, ?secondary],
          ),
        ),
      ),
    );
  }
}
