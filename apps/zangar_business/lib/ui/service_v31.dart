import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_chrome.dart' show serviceGlyph;
import 'strings.dart';
import 'v31_work_theme.dart';

/// The V3.1 frame of the pushed service screens: back bar, scrolling body, optional pinned actions.
class ServicePage extends StatelessWidget {
  const ServicePage({super.key, required this.title, required this.builder, this.bottom, this.actions, this.titleKey});
  final String title;
  final Key? titleKey;
  final WidgetBuilder builder;
  final WidgetBuilder? bottom;
  final List<ZV31IconButton> Function(BuildContext)? actions;

  @override
  Widget build(BuildContext context) => V31WorkTheme(
    child: Builder(
      builder: (context) => Scaffold(
        body: Column(
          children: [
            KeyedSubtree(
              key: titleKey,
              child: ZV31AppBar.back(
                title: title,
                backLabel: Strings.of(context)['back'],
                onBack: () => Navigator.maybePop(context),
                actions: actions?.call(context) ?? const [],
              ),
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

/// The 40 px grey icon tile that leads a row.
class ServiceTile extends StatelessWidget {
  const ServiceTile(this.icon, {super.key});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
      child: Icon(icon, size: 20, color: z.ink),
    );
  }
}

/// «Label — value» line of the details and review frames; the value wraps to the right.
class ServiceFactRow extends StatelessWidget {
  const ServiceFactRow({super.key, required this.label, required this.value, this.valueKey});
  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: ZV31Text.body.copyWith(color: z.inkMuted))),
          const SizedBox(width: 12),
          Expanded(
            child: Text(value, key: valueKey, textAlign: TextAlign.end, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          ),
        ],
      ),
    );
  }
}

/// The catalog state of an offer as a badge (frames «Опубликована»).
class ServiceStateBadge extends StatelessWidget {
  const ServiceStateBadge({super.key, required this.offer});
  final OfferService offer;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final (kind, label) = offer.archived
        ? (ZStatusKind.neutral, s['svcStatusArchived'])
        : offer.awaitsModeration
        ? (ZStatusKind.pending, s['svcStatusModeration'])
        : offer.rejected
        ? (ZStatusKind.danger, s['svcStatusRejected'])
        : offer.active
        ? (ZStatusKind.success, s['svcPublishedPill'])
        : (ZStatusKind.neutral, s['svcInactive']);
    return Align(alignment: Alignment.centerLeft, child: ZStatusBadge(kind: kind, label: label));
  }
}

/// Opens a V3.1 bottom sheet: grab handle, title with its close button, then [children].
Future<T?> showServiceSheet<T>(BuildContext context, {required String title, Key? titleKey, String? subtitle, required List<Widget> Function(BuildContext) children}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => V31WorkTheme(
        child: Builder(
          builder: (context) {
            final z = ZV31.of(context);
            return Material(
              color: z.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(z.radiusSheet)),
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(color: z.controlBorder, borderRadius: BorderRadius.circular(z.radiusFull)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title, key: titleKey, style: ZV31Text.title.copyWith(color: z.ink)),
                                if (subtitle != null) Text(subtitle, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          IconButton(
                            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                            onPressed: () => Navigator.pop(context),
                            style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, minimumSize: const Size(48, 48)),
                            icon: Icon(Icons.close, color: z.ink),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ...children(context),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );

/// The sheet of a consequential action: what it does, the danger button and «Отмена».
Future<bool> confirmServiceSheet(
  BuildContext context, {
  required String title,
  required Key titleKey,
  required String subtitle,
  required String note,
  required String confirmLabel,
  required Key confirmKey,
  required Key cancelKey,
}) async {
  final s = Strings.of(context);
  final confirmed = await showServiceSheet<bool>(
    context,
    title: title,
    titleKey: titleKey,
    subtitle: subtitle,
    children: (context) {
      final z = ZV31.of(context);
      return [
        Text(note, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        const SizedBox(height: 12),
        FilledButton(
          key: confirmKey,
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(backgroundColor: z.dangerBg, foregroundColor: z.dangerFg),
          child: Text(confirmLabel),
        ),
        const SizedBox(height: 4),
        TextButton(key: cancelKey, onPressed: () => Navigator.pop(context, false), child: Text(s['cancel'])),
      ];
    },
  );
  return confirmed ?? false;
}

/// A form field under its caption, as the add and edit frames label inputs.
class ServiceField extends StatelessWidget {
  const ServiceField({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}
