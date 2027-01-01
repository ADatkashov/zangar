import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';
import 'v31_icons.dart';
import 'v31_theme.dart';

/// `V3/Chip`: a choice chip, 40 px pill in a 48 px target. Selected adds a border and a tint, so colour is not the
/// only signal. A null [onTap] disables it.
class ZV31Chip extends StatelessWidget {
  const ZV31Chip({super.key, required this.label, this.selected = false, this.onTap, this.count, this.icon});

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final int? count;
  final ZV31Glyph? icon;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final enabled = onTap != null;
    final ink = !enabled ? z.disabledInk : (selected ? z.onPrimarySoft : z.ink);
    return _Pill(
      selected: selected,
      onTap: onTap,
      height: 40,
      fill: !enabled ? z.disabledBg : (selected ? z.primarySoft : z.surface),
      border: !enabled ? null : BorderSide(color: selected ? z.primary : z.controlBorder, width: selected ? 1.5 : 1),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      children: [
        if (icon != null) ZV31Icon(icon!, size: 18, color: ink),
        Flexible(
          child: Text(label, style: ZV31Text.label.copyWith(color: ink)),
        ),
        if (count != null)
          Text('$count', style: ZV31Text.label.copyWith(color: selected || !enabled ? ink : z.inkMuted)),
      ],
    );
  }
}

/// `V3/FilterChip`: a filter bar item. [value] null shows the chevron and opens the picker with [onTap]; an active
/// filter reads "label: value" and, when [onClear] is set, a tap clears it.
class ZV31FilterChip extends StatelessWidget {
  const ZV31FilterChip({
    super.key,
    required this.label,
    this.value,
    required this.onTap,
    this.onClear,
    this.clearLabel,
  });

  final String label;
  final String? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  /// Read out with the chip when a tap clears it.
  final String? clearLabel;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final active = value != null;
    final clears = active && onClear != null;
    final ink = active ? z.onPrimarySoft : z.ink;
    return _Pill(
      selected: active,
      onTap: clears ? onClear : onTap,
      hint: clears ? clearLabel : null,
      height: 36,
      fill: active ? z.primarySoft : z.surface,
      border: BorderSide(color: active ? z.primary : z.controlBorder),
      padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
      children: [
        Flexible(
          child: Text(active ? '$label: $value' : label, style: ZV31Text.label.copyWith(color: ink)),
        ),
        if (clears)
          ZV31Icon(ZV31Glyph.close, size: 16, color: ink)
        else
          ZV31Icon(ZV31Glyph.chevronDown, size: 16, color: ink),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.selected,
    required this.onTap,
    required this.height,
    required this.fill,
    required this.border,
    required this.padding,
    required this.children,
    this.hint,
  });

  final bool selected;
  final VoidCallback? onTap;
  final double height;
  final Color fill;
  final BorderSide? border;
  final EdgeInsets padding;
  final List<Widget> children;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(z.radiusChip),
      side: border ?? BorderSide.none,
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: onTap != null,
        selected: selected,
        hint: hint,
        // Its own Material, so the fill and the ripple show when the chip sits on a painted box.
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(z.radiusChip),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Ink(
                  decoration: ShapeDecoration(color: fill, shape: shape),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: height),
                    child: Padding(
                      padding: padding,
                      child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: children),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
