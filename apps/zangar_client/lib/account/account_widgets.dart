import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Metrics of the 2026-12-24 profile and settings references (852 px wide canvas) as logical pixels.
double accountPx(BuildContext context, double referencePx) => referencePx * MediaQuery.sizeOf(context).width.clamp(320, 480) / 852;

const accountDanger = Color(0xFFE5202E);

/// The references' cards are a shade off white, letting the lavender page show through.
Color accountCardColor(BuildContext context) {
  final c = ZHomeColors.of(context);
  return Theme.of(context).brightness == Brightness.dark ? c.card : Color.alphaBlend(c.card.withValues(alpha: 0.6), const Color(0xFFF5F1FF));
}

/// White card of grouped rows with the hairline inset to the label.
class AccountCard extends StatelessWidget {
  const AccountCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    double p(double v) => accountPx(context, v);
    final radius = BorderRadius.circular(p(36));
    return Material(
      color: accountCardColor(context),
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.cardBorder)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: p(10)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, indent: p(126), endIndent: p(30), color: c.cardBorder),
            children[i],
          ],
        ]),
      ),
    );
  }
}

/// One row: indigo (or red) outline glyph, label, optional value, chevron.
class AccountRow extends StatelessWidget {
  const AccountRow({super.key, required this.icon, required this.label, required this.onTap, this.value, this.danger = false});
  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    double p(double v) => accountPx(context, v);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: p(101) < 48 ? 48 : p(101)),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: p(38), vertical: p(8)),
          child: Row(children: [
            Icon(icon, size: p(52), color: danger ? accountDanger : c.accent),
            SizedBox(width: p(36)),
            Expanded(child: Text(label, style: zHomeText(size: p(34), weight: FontWeight.w700, color: danger ? accountDanger : c.ink, height: 1.2))),
            if (value != null) ...[
              SizedBox(width: p(12)),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: p(300)),
                child: Text(value!, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: p(31), weight: FontWeight.w500, color: c.hint)),
              ),
            ],
            if (!danger) ...[SizedBox(width: p(14)), Icon(Icons.chevron_right_rounded, size: p(46), color: c.ink)],
          ]),
        ),
      ),
    );
  }
}

/// Centered title with the accent back arrow, shared by the account screens.
class AccountHeader extends StatelessWidget {
  const AccountHeader({super.key, required this.title, required this.backLabel});
  final String title;
  final String backLabel;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    double p(double v) => accountPx(context, v);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: p(20), vertical: p(24)),
      child: Row(children: [
        IconButton(key: const Key('account-back'), tooltip: backLabel, onPressed: () => Navigator.of(context).maybePop(), icon: Icon(Icons.arrow_back_rounded, size: p(56), color: c.accent)),
        Expanded(child: Semantics(header: true, child: Text(title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: p(44), weight: FontWeight.w800, color: c.ink, height: 1.2)))),
        const SizedBox(width: 48),
      ]),
    );
  }
}

/// Page frame of the account screens: lavender wash, header and a scrolling body.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key, required this.title, required this.backLabel, required this.children, this.listKey});
  final String title;
  final String backLabel;
  final List<Widget> children;
  final Key? listKey;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    double p(double v) => accountPx(context, v);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: c.page,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: const Alignment(1.1, -1.05), radius: 0.9, colors: [dark ? const Color(0xFF262050) : const Color(0xFFE4D9FF), dark ? c.page : const Color(0xFFF5F1FF)]),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            AccountHeader(title: title, backLabel: backLabel),
            Expanded(child: ListView(key: listKey, padding: EdgeInsets.fromLTRB(p(30), p(24), p(30), p(60)), children: children)),
          ]),
        ),
      ),
    );
  }
}
