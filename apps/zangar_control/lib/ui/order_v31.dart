import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

// Figma V3.1 building blocks of the order screens.

/// Puts [builder] under the V3.1 work theme, keeping the app's other theme extensions. Buttons are the 48 px size.
class OrderV31Theme extends StatelessWidget {
  const OrderV31Theme({super.key, required this.builder});

  final WidgetBuilder builder;

  static ThemeData of(ThemeData base) {
    final v31 = zangarV31Theme(ZV31Family.work, base.brightness);
    const size = WidgetStatePropertyAll(Size(48, 48));
    return v31.copyWith(
      dialogTheme: v31.dialogTheme.copyWith(constraints: const BoxConstraints(minWidth: 280, maxWidth: 520)),
      extensions: [...base.extensions.values, ...v31.extensions.values],
      filledButtonTheme: FilledButtonThemeData(style: v31.filledButtonTheme.style?.copyWith(minimumSize: size)),
      outlinedButtonTheme: OutlinedButtonThemeData(style: v31.outlinedButtonTheme.style?.copyWith(minimumSize: size)),
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: of(Theme.of(context)),
    child: Builder(builder: builder),
  );
}

/// The V3.1 search field: a 48 px filled pill with the search glyph.
class OrderSearch31 extends StatelessWidget {
  const OrderSearch31({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.maxLength,
    this.suffix,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final int? maxLength;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    OutlineInputBorder border([Color? color]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(z.radiusControl),
      borderSide: color == null ? BorderSide.none : BorderSide(color: color, width: 2),
    );
    return TextField(
      key: const Key('orders-search'),
      controller: controller,
      maxLength: maxLength,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: ZV31Text.body.copyWith(color: z.ink),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: ZV31Text.body.copyWith(color: z.inkMuted),
        counterText: '',
        fillColor: z.surfaceAlt,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        border: border(),
        enabledBorder: border(),
        focusedBorder: border(z.primary),
        prefixIcon: Center(widthFactor: 1, heightFactor: 1, child: ZV31Icon(ZV31Glyph.search, size: 20, color: z.ink)),
        prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 48),
        suffixIcon: suffix,
      ),
    );
  }
}

/// A bordered V3.1 card with an optional heading.
class OrderCard31 extends StatelessWidget {
  const OrderCard31({
    super.key,
    this.title,
    this.trailing,
    required this.children,
    this.padding = const EdgeInsets.all(16),
  });

  final String? title;
  final Widget? trailing;
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Material(
      color: z.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(z.radiusCard),
        side: BorderSide(color: z.divider),
      ),
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(title!, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                  ),
                  ?trailing,
                ],
              ),
              const SizedBox(height: 12),
            ],
            ...children,
          ],
        ),
      ),
    );
  }
}

/// `V3/Chip`: 40 px, control border; the selected one is tinted. A [count] follows after a dot.
class OrderChip31 extends StatelessWidget {
  const OrderChip31({
    super.key,
    required this.label,
    this.selected = false,
    this.count,
    required this.onTap,
    this.chevron = false,
  });

  final String label;
  final int? count;
  final bool selected;
  final bool chevron;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final color = selected ? z.onPrimarySoft : z.ink;
    final style = ZV31Text.label.copyWith(color: color);
    final radius = BorderRadius.circular(z.radiusChip);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? z.primarySoft : z.surface,
                borderRadius: radius,
                border: Border.all(color: selected ? z.primary : z.controlBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: style),
                  if (count != null) ...[Text(' · ', style: style), Text('$count', style: style)],
                  if (chevron) ...[const SizedBox(width: 6), ZV31Icon(ZV31Glyph.chevronDown, size: 16, color: color)],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A filter chip that opens a menu of [values]; "all" clears the filter.
class OrderMenuChip31 extends StatelessWidget {
  const OrderMenuChip31({
    super.key,
    required this.fieldKey,
    required this.label,
    required this.allLabel,
    required this.value,
    required this.values,
    required this.onChanged,
  });

  final String fieldKey;
  final String label;
  final String allLabel;
  final String? value;
  final Map<String, String> values;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final chosen = values[value];
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(onPressed: () => onChanged(null), child: Text(allLabel)),
        for (final e in values.entries)
          MenuItemButton(
            onPressed: () => onChanged(e.key),
            trailingIcon: e.key == value ? const Icon(Icons.check, size: 18) : null,
            child: Text(e.value),
          ),
      ],
      builder: (context, menu, _) => OrderChip31(
        key: Key(fieldKey),
        label: chosen == null ? label : '$label: $chosen',
        selected: chosen != null,
        chevron: true,
        onTap: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}

/// `V3/Segmented` with a key per segment (the shared one has none).
class OrderSegmented31 extends StatelessWidget {
  const OrderSegmented31({super.key, required this.segments, required this.selected, required this.onSelected});

  /// (key, label)
  final List<(String, String)> segments;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusControl);
    return Material(
      color: z.surfaceAlt,
      borderRadius: radius,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, (key, label)) in segments.indexed)
            Semantics(
              button: true,
              selected: i == selected,
              child: InkWell(
                key: Key(key),
                onTap: () => onSelected(i),
                borderRadius: radius,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48, minWidth: 108),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: i == selected
                      ? BoxDecoration(
                          color: z.surface,
                          borderRadius: radius,
                          border: Border.all(color: z.controlBorder),
                        )
                      : null,
                  child: Text(label, style: ZV31Text.label.copyWith(color: i == selected ? z.ink : z.inkMuted)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// `V3/SummaryLine`: muted label, strong value at the right; stacked when very narrow.
class OrderLine31 extends StatelessWidget {
  const OrderLine31(this.label, this.value, {super.key, this.trailing, this.valueColor, this.shortValue = false});

  /// An amount or a count: it keeps its own width and the label takes the rest.
  final bool shortValue;

  final Color? valueColor;

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final text = Text(value, textAlign: TextAlign.end, style: ZV31Text.bodyStrong.copyWith(color: valueColor ?? z.ink));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // A short value leaves the label the room it needs.
          if (shortValue)
            Expanded(child: Text(label, style: ZV31Text.body.copyWith(color: z.inkMuted)))
          else
            Flexible(flex: 2, child: Text(label, style: ZV31Text.body.copyWith(color: z.inkMuted))),
          const SizedBox(width: 16),
          if (shortValue)
            text
          else
            Flexible(
              flex: 3,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: text),
                  if (trailing != null) ...[const SizedBox(width: 8), trailing!],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A muted note block (client comment, operator note).
class OrderQuote31 extends StatelessWidget {
  const OrderQuote31({super.key, required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: ZV31Text.microStrong.copyWith(color: z.inkMuted)),
          const SizedBox(height: 4),
          Text(text, style: ZV31Text.body.copyWith(color: z.ink)),
        ],
      ),
    );
  }
}

/// One line of a vertical order history: a filled check (done), a ring with a dot (current) or an empty ring.
class OrderHistoryLine31 extends StatelessWidget {
  const OrderHistoryLine31({
    super.key,
    required this.done,
    required this.current,
    required this.title,
    this.time,
    this.note,
  });

  final bool done;
  final bool current;
  final String title;
  final String? time;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final mark = done && !current
        ? Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
            child: Icon(Icons.check, size: 16, color: z.onPrimary),
          )
        : Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: current ? z.primary : z.controlBorder, width: 2),
            ),
            child: current
                ? Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
                  )
                : null,
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          mark,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: (current ? ZV31Text.bodyStrong : ZV31Text.body).copyWith(
                    color: done || current ? z.ink : z.inkMuted,
                  ),
                ),
                if (note != null) Text(note!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ],
            ),
          ),
          if (time != null) ...[
            const SizedBox(width: 8),
            Text(time!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ],
        ],
      ),
    );
  }
}

/// `V3/StatusTag` for an order status; [problem] wins over the status word.
ZV31Tone orderTone(String status) => switch (status) {
  'completed' => ZV31Tone.success,
  'declined' || 'cancelled' => ZV31Tone.danger,
  'en_route' || 'arrived' || 'in_progress' => ZV31Tone.info,
  'pending' => ZV31Tone.warning,
  _ => ZV31Tone.neutral,
};

/// Two columns on a wide screen, one under another otherwise. Both sides are always built.
class OrderColumns31 extends StatelessWidget {
  const OrderColumns31({super.key, required this.start, required this.end, this.endWidth, this.breakpoint = 900});

  final List<Widget> start;
  final List<Widget> end;

  /// Fixed width of the right column; without it the columns share the row.
  final double? endWidth;
  final double breakpoint;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      Widget column(List<Widget> children) =>
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: children);
      final wide = bounds.maxWidth >= breakpoint && MediaQuery.textScalerOf(context).scale(16) <= 20;
      if (!wide || start.isEmpty || end.isEmpty) return column([...start, ...end]);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Expanded(child: column(start)),
          if (endWidth != null) SizedBox(width: endWidth, child: column(end)) else Expanded(child: column(end)),
        ],
      );
    },
  );
}

/// The scrolling body of an order card tab. Its content is one child, so nothing below the fold is left unbuilt.
class OrderTabBody31 extends StatelessWidget {
  const OrderTabBody31({super.key, this.listKey, required this.child});

  final Key? listKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.sizeOf(context).width >= 880 ? 24.0 : 16.0;
    return ListView(key: listKey, padding: EdgeInsets.fromLTRB(side, 8, side, 24), children: [child]);
  }
}

/// A square glyph tile with a title and a muted line (`V3/ListRow` inside a card).
class OrderTileRow31 extends StatelessWidget {
  const OrderTileRow31({super.key, required this.glyph, required this.title, this.subtitle, this.body, this.trailing});

  /// A further line in the ink colour.
  final String? body;

  final ZV31Glyph glyph;
  final String title;
  final String? subtitle;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
            child: ZV31Icon(glyph, size: 20, color: z.ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                if (subtitle != null) Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                if (body != null) Text(body!, style: ZV31Text.body.copyWith(color: z.ink)),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), Text(trailing!, style: ZV31Text.bodyStrong.copyWith(color: z.ink))],
        ],
      ),
    );
  }
}

/// `29.12, 16:40`.
String orderWhen31(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}, ${two(d.hour)}:${two(d.minute)}';
}
