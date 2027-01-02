import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

const _star = Color(0xFFFFB400);
const _check = Color(0xFF1FA463);

/// True when the user's font scale is large enough that side-by-side rows must stack to keep every word visible.
bool zLargeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(10) > 13;

/// Yellow star + rating + review count line. [rating] null renders only the [reviews] text (the "no reviews yet" state).
class ZServiceRating extends StatelessWidget {
  const ZServiceRating({super.key, this.rating, required this.reviews, this.size = 30, this.parenthesize = false});
  final String? rating;
  final String reviews;
  final double size;

  /// Shows the count in brackets, "(328 отзывов)", as the reference does; false for text such as "no reviews yet".
  final bool parenthesize;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: u(8),
      runSpacing: u(4),
      children: [
        if (rating != null) ...[
          Icon(Icons.star_rounded, size: u(size + 12), color: _star),
          Text(
            rating!,
            style: zHomeText(size: u(size), weight: FontWeight.w800, color: c.ink, height: 1.2),
          ),
        ],
        Text(
          parenthesize ? '($reviews)' : reviews,
          style: zHomeText(size: u(size - 2), color: parenthesize ? c.ink.withValues(alpha: 0.85) : c.hint, height: 1.2),
        ),
      ],
    );
  }
}

/// Main card: title, description, rating and the price.
class ZServiceInfoCard extends StatelessWidget {
  const ZServiceInfoCard({super.key, required this.title, required this.description, required this.rating, required this.price, this.footer, this.badges = const []});

  /// Short facts above the title (category, fixed price).
  final List<String> badges;
  final String title;
  final String description;
  final Widget rating;

  /// The advantage tiles shown inside the card under the rating line (null or empty: none).
  final Widget? footer;

  /// The already formatted price ("от 6 000 ₸"); null hides it (nothing is invented).
  final String? price;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final priceText = price == null
        ? null
        : Text(
            price!,
            key: const Key('details-price'),
            style: zHomeText(size: u(40), weight: FontWeight.w800, color: c.price, height: 1.15),
          );
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (badges.isNotEmpty) ...[
          Wrap(spacing: u(14), runSpacing: u(10), children: [
            for (final b in badges)
              Container(
                padding: EdgeInsets.symmetric(horizontal: u(20), vertical: u(8)),
                decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(u(24))),
                child: Text(b, style: zHomeText(size: u(24), weight: FontWeight.w700, color: c.ink, height: 1.2)),
              ),
          ]),
          SizedBox(height: u(18)),
        ],
        Text(
          title,
          key: const Key('details-title'),
          style: zHomeText(size: u(44), weight: FontWeight.w800, color: c.ink, height: 1.15),
        ),
        if (description.isNotEmpty) ...[
          SizedBox(height: u(10)),
          Text(
            description,
            style: zHomeText(size: u(28), color: c.ink.withValues(alpha: 0.85), height: 1.3),
          ),
        ],
        SizedBox(height: u(18)),
      ],
    );
    // As in the reference the title and the description use the whole card width; the rating and the price share the last line.
    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titleBlock,
        if (zLargeText(context) || priceText == null) ...[
          rating,
          if (priceText != null) ...[SizedBox(height: u(16)), priceText],
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: rating),
              SizedBox(width: u(20)),
              Flexible(
                child: Align(alignment: Alignment.centerRight, child: priceText),
              ),
            ],
          ),
      ],
    );
    return _CardShell(
      padding: EdgeInsets.all(u(32)),
      child: footer == null
          ? head
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                head,
                SizedBox(height: u(26)),
                footer!,
              ],
            ),
    );
  }
}

/// One advantage tile (icon above text).
@immutable
class ZBenefit {
  const ZBenefit(this.icon, this.text);
  final IconData icon;
  final String text;
}

/// Row of equal advantage tiles; stacks vertically for very large system fonts so no word is cut.
class ZBenefitsRow extends StatelessWidget {
  const ZBenefitsRow({super.key, required this.items});
  final List<ZBenefit> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    Widget tile(ZBenefit b, bool wide) => Container(
      constraints: BoxConstraints(minHeight: u(96)),
      padding: EdgeInsets.symmetric(horizontal: u(wide ? 24 : 16), vertical: u(14)),
      decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(30))),
      child: Row(
        children: [
          Icon(b.icon, size: u(wide ? 52 : 50), color: c.accent),
          SizedBox(width: u(wide ? 20 : 12)),
          Expanded(
            child: Text(
              b.text,
              style: zHomeText(size: u(wide ? 26 : 23), weight: FontWeight.w500, color: c.ink, height: 1.2),
            ),
          ),
        ],
      ),
    );
    if (zLargeText(context)) {
      return Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[if (i > 0) SizedBox(height: u(16)), SizedBox(width: double.infinity, child: tile(items[i], true))],
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[if (i > 0) SizedBox(width: u(14)), Expanded(child: tile(items[i], false))],
        ],
      ),
    );
  }
}

/// "What is included": bold title and a soft block with green check marks.
class ZIncludedCard extends StatelessWidget {
  const ZIncludedCard({super.key, required this.title, required this.items});
  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return _CardShell(
      padding: EdgeInsets.all(u(32)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: zHomeText(size: u(36), weight: FontWeight.w800, color: c.ink, height: 1.2),
          ),
          SizedBox(height: u(18)),
          Container(
            key: const Key('included-list'),
            width: double.infinity,
            padding: EdgeInsets.symmetric(horizontal: u(20), vertical: u(22)),
            decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(28))),
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : u(14)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: u(38),
                          height: u(38),
                          child: Icon(Icons.check_rounded, size: u(40), weight: 700, color: _check),
                        ),
                        SizedBox(width: u(22)),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(top: u(4)),
                            child: Text(
                              items[i],
                              style: zHomeText(size: u(28), color: c.ink, height: 1.2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.child, required this.padding});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(36)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: child,
    );
  }
}

/// A tinted reassurance line with a shield, e.g. «Оплата после работы · 0% комиссии».
class ZServiceNote extends StatelessWidget {
  const ZServiceNote({super.key, required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Container(
      padding: EdgeInsets.all(u(28)),
      decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(u(30))),
      child: Row(children: [
        Icon(Icons.verified_user_rounded, color: c.accent, size: u(52)),
        SizedBox(width: u(24)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: zHomeText(size: u(28), weight: FontWeight.w800, color: c.ink, height: 1.25)),
            SizedBox(height: u(4)),
            Text(body, style: zHomeText(size: u(24), color: c.hint, height: 1.3)),
          ]),
        ),
      ]),
    );
  }
}
