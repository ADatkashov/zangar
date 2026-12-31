import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_chrome.dart' show serviceGlyph;
import 'strings.dart';
import 'v31_work_theme.dart';

/// The V3.1 frame of the pushed service screens: back bar, scrolling body, optional pinned actions.
class ServicePage extends StatelessWidget {
  const ServicePage({super.key, required this.title, required this.builder, this.bottom, this.actions});
  final String title;
  final WidgetBuilder builder;
  final WidgetBuilder? bottom;
  final List<ZV31IconButton> Function(BuildContext)? actions;

  @override
  Widget build(BuildContext context) => V31WorkTheme(
    child: Builder(
      builder: (context) => Scaffold(
        body: Column(
          children: [
            ZV31AppBar.back(
              title: title,
              backLabel: Strings.of(context)['back'],
              onBack: () => Navigator.maybePop(context),
              actions: actions?.call(context) ?? const [],
            ),
            Expanded(child: Builder(builder: builder)),
            if (bottom != null)
              SafeArea(
                top: false,
                child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: Builder(builder: bottom!)),
              ),
          ],
        ),
      ),
    ),
  );
}

/// The offer's cover, or an honest category-glyph tile when the server has none.
class ServiceThumb extends StatelessWidget {
  const ServiceThumb({super.key, required this.title, this.url, this.size = 56, this.imageKey});
  final String title;
  final String? url;
  final double size;
  final Key? imageKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusThumb);
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: radius),
      child: Icon(serviceGlyph(title), size: size * .43, color: z.ink),
    );
    final link = url;
    if (link == null) return fallback;
    return ClipRRect(
      borderRadius: radius,
      child: Image.network(link, key: imageKey, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
    );
  }
}

/// The grey 56 px search field of the list frames.
class ServiceSearchField extends StatelessWidget {
  const ServiceSearchField({super.key, required this.controller, required this.hint, required this.onChanged});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(z.radiusControl), borderSide: BorderSide.none);
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: z.surfaceAlt,
        border: border,
        enabledBorder: border,
        prefixIcon: Padding(padding: const EdgeInsets.all(14), child: ZV31Icon(ZV31Glyph.search, size: 20, color: z.ink)),
      ),
    );
  }
}

/// A selectable 40 px chip (primary-soft when selected), 48 px touch target.
class ServiceChip extends StatelessWidget {
  const ServiceChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(z.radiusChip),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: selected ? z.primarySoft : null,
              borderRadius: BorderRadius.circular(z.radiusChip),
              border: Border.all(color: selected ? z.primary : z.controlBorder),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(label, style: ZV31Text.captionStrong.copyWith(color: selected ? z.onPrimarySoft : z.ink)),
            ),
          ),
        ),
      ),
    );
  }
}
