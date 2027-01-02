import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/text_fit.dart';

import '../ui/client_theme.dart';

/// Puts a ported screen or block under the shared V3.1 theme (colours, Golos Text, shapes). Where that theme is
/// already ambient it adds none: a copy would be captured by dialogs and sheets, which would then keep the old
/// colours when the system theme changes while they are open.
class AccountTheme extends StatelessWidget {
  const AccountTheme({super.key, required this.builder});
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final ambient = Theme.of(context);
    if (ambient.extension<ZV31>() != null) return Builder(builder: builder);
    return Theme(data: clientTheme(ambient.brightness), child: Builder(builder: builder));
  }
}

/// Figma `V3/elevation/card`.
final cardShadow = [
  BoxShadow(color: ZV31.clientLight.ink.withValues(alpha: 0.05), offset: const Offset(0, 2), blurRadius: 6),
  BoxShadow(color: ZV31.clientLight.ink.withValues(alpha: 0.07), offset: const Offset(0, 10), blurRadius: 28, spreadRadius: -8),
];

/// V3.1 group of rows: a card without dividers, as the client frames draw it.
class AccountCard extends StatelessWidget {
  const AccountCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AccountTheme(
        builder: (context) => DecoratedBox(
          decoration: ShapeDecoration(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ZV31.of(context).radiusCard)), shadows: cardShadow),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
        ),
      );
}

/// V3.1 list row: the shared [ZV31ListRow] behind a soft glyph square. A destructive row, and one that acts at
/// once, are drawn here: the shared row always adds a chevron and has no destructive colour.
class AccountRow extends StatelessWidget {
  const AccountRow({super.key, required this.icon, required this.label, required this.onTap, this.value, this.danger = false, this.chevron = true});
  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onTap;
  final bool danger;

  /// False for a row that acts at once instead of opening something.
  final bool chevron;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        final glyph = AccountGlyph(icon: icon, color: danger ? z.dangerFg : z.ink);
        if (chevron && !danger) {
          return Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: ZV31ListRow(title: label, subtitle: value, leading: glyph, onTap: onTap));
        }
        return InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 66),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(children: [
                glyph,
                const SizedBox(width: 12),
                Expanded(child: Text(label, style: ZV31Text.subtitle.copyWith(color: danger ? z.dangerFg : z.ink))),
              ]),
            ),
          ),
        );
      });
}

/// The soft square behind a row's glyph.
class AccountGlyph extends StatelessWidget {
  const AccountGlyph({super.key, required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
      child: Icon(icon, size: 20, color: color),
    );
  }
}

/// V3.1 bar of a pushed screen: the back arrow and a centred title.
class AccountHeader extends StatelessWidget {
  const AccountHeader({super.key, required this.title, required this.backLabel});
  final String title;
  final String backLabel;

  @override
  Widget build(BuildContext context) => AccountTheme(
        // The title has one line's room between the two 48 dp sides: past this scale a long word would break.
        builder: (_) => MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.4,
          child: ZV31AppBar.back(title: title, backLabel: backLabel, onBack: () => Navigator.of(context).maybePop()),
        ),
      );
}

/// Page frame of the account screens: header and a scrolling body.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key, required this.title, required this.backLabel, required this.children, this.listKey, this.footer});

  /// Pinned under the scrolling body (a form's send button).
  final Widget? footer;
  final String title;
  final String backLabel;
  final List<Widget> children;
  final Key? listKey;

  @override
  Widget build(BuildContext context) => AccountTheme(
        builder: (_) => Scaffold(
          body: Column(children: [
            AccountHeader(title: title, backLabel: backLabel),
            Expanded(child: ListView(key: listKey, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: children)),
            if (footer case final below?) SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 16), child: SizedBox(width: double.infinity, child: below))),
          ]),
        ),
      );
}

/// The V3.1 segmented control (127:104328, 127:104551): keyed segments, stacked once a word no longer fits.
class AccountSegments<T> extends StatelessWidget {
  const AccountSegments({super.key, required this.segments, required this.selected, required this.onSelected});
  final List<(Key, String, T)> segments;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        final radius = BorderRadius.circular(z.radiusControl);
        Widget segment(Key key, String label, T value) {
          final on = selected == value;
          return Semantics(
            button: true,
            selected: on,
            inMutuallyExclusiveGroup: true,
            child: InkWell(
              key: key,
              borderRadius: radius,
              onTap: () => onSelected(value),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: on ? BoxDecoration(color: z.surface, borderRadius: radius, border: Border.all(color: z.controlBorder)) : null,
                child: Text(label, textAlign: TextAlign.center, style: ZV31Text.label.copyWith(color: on ? z.ink : z.inkMuted)),
              ),
            ),
          );
        }

        return Material(
          color: z.surfaceAlt,
          borderRadius: radius,
          child: LayoutBuilder(builder: (context, box) {
            // One above another once a share of the width (less padding and border) is narrower than a word.
            final beside = wordsFit(context, [for (final e in segments) e.$2], ZV31Text.label, box.maxWidth / segments.length - 18);
            final drawn = [for (final (key, label, value) in segments) segment(key, label, value)];
            return beside ? Row(children: [for (final w in drawn) Expanded(child: w)]) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: drawn);
          }),
        );
      });
}
