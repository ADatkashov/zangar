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

/// V3.1 group of rows: a raised card without dividers.
class AccountCard extends StatelessWidget {
  const AccountCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final radius = BorderRadius.circular(22);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: _cardShadow),
      child: Material(
        color: c.card,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ),
    );
  }
}

const _cardShadow = [
  BoxShadow(color: Color(0x0D241738), offset: Offset(0, 2), blurRadius: 6),
  BoxShadow(color: Color(0x12241738), offset: Offset(0, 10), blurRadius: 28, spreadRadius: -8),
];

/// V3.1 list row: glyph in a soft square, label, optional value, chevron.
class AccountRow extends StatelessWidget {
  const AccountRow({super.key, required this.icon, required this.label, required this.onTap, this.value, this.danger = false, this.dot = false, this.chevron = true});
  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onTap;
  final bool danger;

  /// False for a row that acts at once instead of opening something.
  final bool chevron;

  /// Something unread behind this row.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final ink = danger ? accountDanger : c.ink;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 66),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(children: [
            AccountGlyph(icon: icon, color: ink, dot: dot),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(label, style: zHomeText(size: 16, weight: FontWeight.w600, color: ink, height: 22 / 16)),
                if (value != null) ...[
                  const SizedBox(height: 2),
                  Text(value!, style: zHomeText(size: 13, weight: FontWeight.w400, color: c.hint, height: 18 / 13)),
                ],
              ]),
            ),
            if (!danger && chevron) ...[const SizedBox(width: 12), Icon(Icons.chevron_right_rounded, size: 20, color: c.ink)],
          ]),
        ),
      ),
    );
  }
}

/// The soft square behind a row's glyph, with a dot when something is unread.
class AccountGlyph extends StatelessWidget {
  const AccountGlyph({super.key, required this.icon, required this.color, this.dot = false});
  final IconData icon;
  final Color color;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(14)),
      child: Stack(alignment: Alignment.center, children: [
        Icon(icon, size: 20, color: color),
        if (dot) Positioned(top: 8, right: 8, child: Container(key: const Key('row-unread'), width: 8, height: 8, decoration: BoxDecoration(color: c.badge, shape: BoxShape.circle))),
      ]),
    );
  }
}

/// V3.1 bar of a pushed screen: the back arrow and a centred title.
class AccountHeader extends StatelessWidget {
  const AccountHeader({super.key, required this.title, required this.backLabel});
  final String title;
  final String backLabel;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(children: [
        IconButton(key: const Key('account-back'), tooltip: backLabel, onPressed: () => Navigator.of(context).maybePop(), icon: Icon(Icons.arrow_back_rounded, size: 24, color: c.ink)),
        Expanded(child: Semantics(header: true, child: Text(title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: 16, weight: FontWeight.w600, color: c.ink, height: 22 / 16)))),
        const SizedBox(width: 48),
      ]),
    );
  }
}

/// Page frame of the account screens: header and a scrolling body.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key, required this.title, required this.backLabel, required this.children, this.listKey});
  final String title;
  final String backLabel;
  final List<Widget> children;
  final Key? listKey;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          AccountHeader(title: title, backLabel: backLabel),
          Expanded(child: ListView(key: listKey, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: children)),
        ]),
      ),
    );
  }
}
