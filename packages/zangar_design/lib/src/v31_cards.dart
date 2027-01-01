import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';
import 'v31_icons.dart';
import 'v31_theme.dart';

// V3.1 status, search, switches and cards (design not accepted). Use them under `zangarV31Theme`.

/// The tone of a [ZV31StatusTag]; each has its own tint and icon.
enum ZV31Tone { neutral, info, success, warning, danger }

/// `V3/StatusTag`: one status system for all apps, tint + icon + word.
class ZV31StatusTag extends StatelessWidget {
  const ZV31StatusTag(this.label, {super.key, this.tone = ZV31Tone.neutral, this.showIcon = true});

  final String label;
  final ZV31Tone tone;
  final bool showIcon;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final (bg, fg, glyph) = switch (tone) {
      ZV31Tone.neutral => (z.surfaceAlt, z.inkMuted, ZV31Glyph.clock),
      ZV31Tone.info => (z.primarySoft, z.onPrimarySoft, ZV31Glyph.info),
      ZV31Tone.success => (z.successBg, z.successFg, ZV31Glyph.checkCircle),
      ZV31Tone.warning => (z.warningBg, z.warningFg, ZV31Glyph.clock),
      ZV31Tone.danger => (z.dangerBg, z.dangerFg, ZV31Glyph.errorCircle),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(z.radiusTag)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showIcon) ...[ZV31Icon(glyph, size: 14, color: fg), const SizedBox(width: 4)],
          Flexible(
            child: Text(label, style: ZV31Text.microStrong.copyWith(color: fg)),
          ),
        ],
      ),
    );
  }
}

/// `V3/Search`: a 56 px search field with a clear button and an optional filter button.
class ZV31Search extends StatefulWidget {
  const ZV31Search({
    super.key,
    required this.hint,
    required this.clearLabel,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.onFilter,
    this.filterLabel,
  }) : assert(onFilter == null || filterLabel != null);

  final String hint;
  final String clearLabel;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onFilter;
  final String? filterLabel;

  @override
  State<ZV31Search> createState() => _ZV31SearchState();
}

class _ZV31SearchState extends State<ZV31Search> {
  TextEditingController? _own;

  TextEditingController get _controller => widget.controller ?? (_own ??= TextEditingController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    OutlineInputBorder border([Color? color]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(z.radiusControl),
      borderSide: color == null ? BorderSide.none : BorderSide(color: color, width: 2),
    );
    return TextField(
      controller: _controller,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      textInputAction: TextInputAction.search,
      style: ZV31Text.bodyStrong.copyWith(color: z.ink),
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: ZV31Text.body.copyWith(color: z.inkMuted),
        fillColor: z.surfaceAlt,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: border(),
        enabledBorder: border(),
        focusedBorder: border(z.primary),
        prefixIconConstraints: const BoxConstraints(minWidth: 50, minHeight: 56),
        prefixIcon: Center(widthFactor: 1, child: ZV31Icon(ZV31Glyph.search, size: 22, color: z.ink)),
        suffixIcon: ValueListenableBuilder(
          valueListenable: _controller,
          builder: (context, value, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (value.text.isNotEmpty)
                IconButton(
                  tooltip: widget.clearLabel,
                  onPressed: () {
                    _controller.clear();
                    widget.onChanged?.call('');
                  },
                  icon: ZV31Icon(ZV31Glyph.close, size: 20, color: z.inkMuted),
                ),
              if (widget.onFilter != null)
                IconButton(
                  tooltip: widget.filterLabel,
                  onPressed: widget.onFilter,
                  icon: ZV31Icon(ZV31Glyph.filter, size: 22, color: z.primary),
                ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

/// `V3/Segmented`: a 2 or 3 way switch.
class ZV31Segmented<T> extends StatelessWidget {
  const ZV31Segmented({super.key, required this.segments, required this.selected, required this.onSelected});

  final Map<T, String> segments;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusControl);
    return Material(
      color: z.surfaceAlt,
      borderRadius: radius,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, entry) in segments.entries.indexed) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: Semantics(
                  button: true,
                  selected: entry.key == selected,
                  inMutuallyExclusiveGroup: true,
                  child: InkWell(
                    onTap: () => onSelected(entry.key),
                    borderRadius: radius,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(4),
                      decoration: entry.key == selected
                          ? BoxDecoration(
                              color: z.surface,
                              borderRadius: radius,
                              border: Border.all(color: z.controlBorder),
                            )
                          : null,
                      child: Text(
                        entry.value,
                        textAlign: TextAlign.center,
                        style: ZV31Text.label.copyWith(color: entry.key == selected ? z.ink : z.inkMuted),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// `V3/Avatar`: initials unless the person uploaded a photo. 40 or 56 px.
class ZV31Avatar extends StatelessWidget {
  const ZV31Avatar({super.key, required this.initials, this.photo, this.size = 40}) : assert(size == 40 || size == 56);

  final String initials;
  final ImageProvider? photo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final text = Center(
      child: Text(
        initials,
        textScaler: TextScaler.noScaling,
        style: (size == 40 ? ZV31Text.captionStrong : ZV31Text.subtitle).copyWith(color: z.onPrimarySoft),
      ),
    );
    final image = photo;
    return ClipOval(
      child: ColoredBox(
        color: z.primarySoft,
        child: SizedBox.square(
          dimension: size,
          child: image == null ? text : Image(image: image, fit: BoxFit.cover, errorBuilder: (_, _, _) => text),
        ),
      ),
    );
  }
}

/// `V3/ServiceCard`: a 232 px carousel card. Without [photo] a plain tile is shown; without [rating] no stars.
class ZV31ServiceCard extends StatelessWidget {
  const ZV31ServiceCard({super.key, required this.title, this.price, this.rating, this.photo, this.onTap});

  final String title;
  final String? price;
  final String? rating;
  final ImageProvider? photo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final image = photo;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(z.radiusCard),
      side: BorderSide(color: z.divider),
    );
    final blank = ColoredBox(color: z.surfaceAlt);
    return SizedBox(
      width: 232,
      child: DecoratedBox(
        // Figma V3/elevation/card.
        decoration: ShapeDecoration(
          shape: shape,
          shadows: [
            BoxShadow(color: ZV31.clientLight.ink.withValues(alpha: 0.05), offset: const Offset(0, 2), blurRadius: 6),
            BoxShadow(
              color: ZV31.clientLight.ink.withValues(alpha: 0.07),
              offset: const Offset(0, 10),
              blurRadius: 28,
              spreadRadius: -8,
            ),
          ],
        ),
        child: Material(
          color: z.surface,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: MergeSemantics(
            child: InkWell(
              onTap: onTap,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 112,
                    width: double.infinity,
                    child: image == null
                        ? blank
                        : Image(image: image, fit: BoxFit.cover, errorBuilder: (_, _, _) => blank),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: ZV31Text.subtitle.copyWith(color: z.ink),
                        ),
                        if (rating != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 4,
                            children: [
                              ZV31Icon(ZV31Glyph.star, size: 16, color: z.accent),
                              Text(rating!, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
                            ],
                          ),
                        if (price != null) Text(price!, style: ZV31Text.bodyStrong.copyWith(color: z.primary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `V3/OrderCard`: an order or booking in a list, with up to two buttons (secondary first, then primary).
class ZV31OrderCard extends StatelessWidget {
  const ZV31OrderCard({
    super.key,
    required this.title,
    this.status,
    this.time,
    this.price,
    this.meta,
    this.actions = const [],
    this.onTap,
  }) : assert(actions.length <= 2);

  final String title;
  final ZV31StatusTag? status;
  final String? time;
  final String? price;
  final String? meta;
  final List<Widget> actions;
  final VoidCallback? onTap;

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
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              if (status != null || time != null)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ?status,
                    if (time != null) Text(time!, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
                  ],
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                  ),
                  if (price != null) Text(price!, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                ],
              ),
              if (meta != null) Text(meta!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              if (actions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  // Buttons inside a card are the 48 px size, not the 56 px of the bottom zone.
                  child: Theme(
                    data: _compactButtons(Theme.of(context)),
                    child: Row(spacing: 8, children: [for (final action in actions) Expanded(child: action)]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

ThemeData _compactButtons(ThemeData theme) {
  const size = WidgetStatePropertyAll(Size(48, 48));
  return theme.copyWith(
    filledButtonTheme: FilledButtonThemeData(style: theme.filledButtonTheme.style?.copyWith(minimumSize: size)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: theme.outlinedButtonTheme.style?.copyWith(minimumSize: size)),
  );
}

/// `V3/PriceBar`: the docked checkout bar with one primary button; it replaces the tab bar. The button moves under the
/// text when both do not fit side by side.
class ZV31PriceBar extends StatelessWidget {
  const ZV31PriceBar({super.key, required this.title, this.meta, required this.action, required this.onPressed});

  final String title;
  final String? meta;
  final String action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
        if (meta != null) Text(meta!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
    );
    final button = FilledButton(
      onPressed: onPressed,
      child: Text(action, textAlign: TextAlign.center),
    );
    return DecoratedBox(
      decoration: BoxDecoration(color: z.surface, boxShadow: ZV31.dockShadow),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 24),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final side = constraints.maxWidth - 16 - 178;
              return side >= MediaQuery.textScalerOf(context).scale(120)
                  ? Row(
                      spacing: 16,
                      children: [
                        Expanded(child: text),
                        SizedBox(width: 178, child: button),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: [text, button],
                    );
            },
          ),
        ),
      ),
    );
  }
}

/// `V3/SectionHeader`: a 48 px row with the section title and an optional text action.
class ZV31SectionHeader extends StatelessWidget {
  const ZV31SectionHeader({super.key, required this.title, this.action, this.actionKey, this.onAction});

  final String title;
  final String? action;
  final Key? actionKey;
  final VoidCallback? onAction;

  static const _button = Size(48, 48);

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: _button.height),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: ZV31Text.section.copyWith(color: z.ink)),
            ),
          ),
          if (action != null)
            TextButton(
              key: actionKey,
              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: _button),
              onPressed: onAction,
              child: Text(action!, style: ZV31Text.label.copyWith(color: z.primary)),
            ),
        ],
      ),
    );
  }
}

/// `V3/SummaryLine`: a price or detail line. [total] is the bold sum at the end of a breakdown; with [onTap] the
/// value is a link. The value moves under the label when both do not fit.
class ZV31SummaryLine extends StatelessWidget {
  const ZV31SummaryLine({super.key, required this.label, required this.value, this.total = false, this.onTap});

  final String label;
  final String value;
  final bool total;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final link = onTap != null;
    final line = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: link ? WrapCrossAlignment.center : WrapCrossAlignment.start,
          spacing: 16,
          runSpacing: 4,
          children: [
            Text(label, style: total ? ZV31Text.subtitle.copyWith(color: z.ink) : ZV31Text.body.copyWith(color: z.inkMuted)),
            Text(
              value,
              style: total
                  ? ZV31Text.title.copyWith(color: z.ink)
                  : ZV31Text.bodyStrong.copyWith(color: link ? z.primary : z.ink),
            ),
          ],
        ),
      ),
    );
    return MergeSemantics(
      child: link
          ? InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Center(heightFactor: 1, child: line),
              ),
            )
          : line,
    );
  }
}
