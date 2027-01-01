import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Pieces shared by the V3.1 order screens.

/// A selectable outlined pill (`V3/Chip`). [semanticsChecked] makes it a checkbox rather than a single choice.
class OrderPill extends StatelessWidget {
  const OrderPill({super.key, required this.label, required this.selected, required this.onTap, this.semanticsChecked = false});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final bool semanticsChecked;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Semantics(
      container: true,
      button: !semanticsChecked,
      selected: semanticsChecked ? null : selected,
      checked: semanticsChecked ? selected : null,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 64),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: ShapeDecoration(
            color: selected ? z.primarySoft : null,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusChip), side: BorderSide(color: selected ? z.primary : z.controlBorder)),
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(label, textAlign: TextAlign.center, style: ZV31Text.label.copyWith(color: selected ? z.onPrimarySoft : z.ink)),
          ),
        ),
            ),
          ),
      ),
    );
  }
}

/// The bar under the scrolling body that holds the screen's actions.
class OrderDock extends StatelessWidget {
  const OrderDock({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: z.surface, border: Border(top: BorderSide(color: z.divider))),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      ),
    );
  }
}

/// A heading inside a padded V3.1 list.
class OrderHeading extends StatelessWidget {
  const OrderHeading(this.text, {super.key, this.top = 16});
  final String text;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 10),
        child: Semantics(header: true, child: Text(text, style: ZV31Text.section.copyWith(color: ZV31.of(context).ink))),
      );
}

/// Round initials of a person.
class OrderAvatar extends StatelessWidget {
  const OrderAvatar({super.key, required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final initials = name.split(' ').where((p) => p.isNotEmpty).take(2).map((p) => p.characters.first.toUpperCase()).join();
    return ExcludeSemantics(
      child: CircleAvatar(radius: 20, backgroundColor: z.primarySoft, child: Text(initials, style: ZV31Text.label.copyWith(color: z.onPrimarySoft))),
    );
  }
}

/// A success or failure mark with a title and a line of text, centred (`V3/State`).
class OrderResult extends StatelessWidget {
  const OrderResult({super.key, required this.title, this.titleKey, this.body, this.failed = false, this.children = const []});
  final String title;
  final Key? titleKey;
  final String? body;
  final bool failed;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(radius: 32, backgroundColor: failed ? z.dangerBg : z.successBg, child: Icon(failed ? Icons.error_outline_rounded : Icons.check_rounded, color: failed ? z.dangerFg : z.successFg, size: 32)),
          const SizedBox(height: 16),
          Text(title, key: titleKey, textAlign: TextAlign.center, style: ZV31Text.headline.copyWith(color: z.ink)),
          if (body != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(body!, textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted))),
          ...children,
        ]),
      ),
    );
  }
}
