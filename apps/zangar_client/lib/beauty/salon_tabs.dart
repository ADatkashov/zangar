import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../service_details/strings_details.dart' show ratingLabel, reviewCountLabel;
import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, weekdayShort;
import 'beauty_text.dart';
import 'beauty_ui.dart';

enum SalonTab { services, masters, reviews, about }

/// Underlined tabs of the reference.
class SalonTabBar extends StatelessWidget {
  const SalonTabBar({super.key, required this.current, required this.onSelected});
  final SalonTab current;
  final ValueChanged<SalonTab> onSelected;

  static const _labels = {SalonTab.services: 'beTabServices', SalonTab.masters: 'beTabMasters', SalonTab.reviews: 'beTabReviews', SalonTab.about: 'beTabAbout'};

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.cardBorder))),
      child: Row(children: [
        for (final t in SalonTab.values)
          Expanded(
            child: Semantics(
              button: true,
              selected: t == current,
              child: InkWell(
                key: Key('salon-tab-${t.name}'),
                onTap: () => onSelected(t),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(vertical: u(16), horizontal: u(4)),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 3, color: t == current ? c.accent : Colors.transparent))),
                  child: Text(s[_labels[t]!], maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), weight: t == current ? FontWeight.w800 : FontWeight.w600, color: t == current ? c.accent : c.hint)),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// A selectable service row: title, duration, price and the round mark.
class ServiceRow extends StatelessWidget {
  const ServiceRow({super.key, required this.offer, required this.selected, required this.onTap});
  final SalonOffer offer;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final description = offer.description ?? '';
    return Padding(
      padding: EdgeInsets.fromLTRB(u(37), 0, u(37), u(16)),
      child: Semantics(
        button: true,
        selected: selected,
        child: BeautyCard(
          key: Key('service-${offer.id}'),
          selected: selected,
          onTap: onTap,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(offer.title, style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                if (description.isNotEmpty) Text(description, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(25), color: c.hint, height: 1.3)),
                SizedBox(height: u(6)),
                Text(minutesText(s, offer.minutes), style: zHomeText(size: u(26), color: c.hint)),
              ]),
            ),
            SizedBox(width: u(14)),
            // Wraps under large text instead of pushing the radio off the row.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: u(270)),
              child: Text(priceText(s, offer.price, from: offer.priceFrom), textAlign: TextAlign.end, style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.price)),
            ),
            SizedBox(width: u(20)),
            Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: selected ? c.accent : c.hint, size: u(48)),
          ]),
        ),
      ),
    );
  }
}

/// «Любой свободный» and the salon's available specialists.
class MasterStrip extends StatelessWidget {
  const MasterStrip({super.key, required this.masters, required this.selected, required this.onSelected});
  final List<SalonMaster> masters;
  final String? selected;
  final ValueChanged<SalonMaster?> onSelected;

  Widget _item(BuildContext context, Key key, SalonMaster? m, String name) {
    final u = context.hpx;
    final on = selected == m?.id;
    return Padding(
      padding: EdgeInsets.only(right: u(14)),
      child: SizedBox(
        width: u(210),
        child: Semantics(
          button: true,
          selected: on,
          child: BeautyCard(
            key: key,
            selected: on,
            onTap: () => onSelected(m),
            padding: EdgeInsets.all(u(14)),
            child: Column(children: [
              BeautyPhoto(url: m?.photoUrl, cacheKey: 'master-${m?.id}', icon: m == null ? Icons.groups_outlined : Icons.person_outline_rounded, radius: 60, width: u(120), height: u(120)),
              SizedBox(height: u(10)),
              Text(name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(25), weight: FontWeight.w700, color: ZHomeColors.of(context).ink, height: 1.2)),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: context.hpx(37)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _item(context, const Key('master-any'), null, Strings.of(context)['beAnyMaster']),
        for (final m in masters) _item(context, Key('master-${m.id}'), m, m.name),
      ]),
    );
  }
}

/// Published reviews of the salon; only what the server returns.
class SalonReviewList extends StatelessWidget {
  const SalonReviewList({super.key, required this.page, required this.failed, required this.onRetry, required this.onMore});
  final PublicReviewPage? page;
  final bool failed;
  final VoidCallback onRetry;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final data = page;
    if (data == null) {
      return failed
          ? BeautyMessage(key: const Key('reviews-error'), icon: Icons.cloud_off_rounded, title: s['beLoadFailed'], action: s['retry'], onAction: onRetry)
          : Padding(padding: EdgeInsets.all(u(60)), child: const Center(child: CircularProgressIndicator()));
    }
    if (data.items.isEmpty) return BeautyMessage(key: const Key('reviews-empty'), icon: Icons.rate_review_outlined, title: s['beNoReviews']);
    return Padding(
      padding: EdgeInsets.fromLTRB(u(37), u(24), u(37), 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (data.average != null) Text('${ratingLabel(s.lang, data.average!)} · ${reviewCountLabel(s.lang, data.total)}', style: zHomeText(size: u(46), weight: FontWeight.w800, color: c.ink)),
        SizedBox(height: u(18)),
        for (final r in data.items) Padding(padding: EdgeInsets.only(bottom: u(16)), child: _ReviewCard(review: r)),
        if (onMore != null) Center(child: TextButton(key: const Key('reviews-more'), onPressed: onMore, child: Text(s['beMoreReviews']))),
      ]),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});
  final PublicReview review;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final r = review;
    final comment = r.comment ?? '';
    return BeautyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Semantics(
            label: s['beStars'].replaceAll('{n}', '${r.rating}'),
            child: Row(children: [for (var i = 1; i <= 5; i++) Icon(i <= r.rating ? Icons.star_rounded : Icons.star_border_rounded, color: refStar, size: u(34))]),
          ),
          const Spacer(),
          Text(formatDay(s.lang, r.createdOn), style: zHomeText(size: u(24), color: c.hint)),
        ]),
        SizedBox(height: u(8)),
        Text([r.serviceTitle, ?r.specialistName].join(' · '), style: zHomeText(size: u(26), weight: FontWeight.w700, color: c.ink)),
        if (comment.isNotEmpty) Text(comment, style: zHomeText(size: u(28), color: c.ink, height: 1.35)),
      ]),
    );
  }
}

/// Address and the weekly hours.
class SalonAbout extends StatelessWidget {
  const SalonAbout({super.key, required this.detail});
  final SalonDetail detail;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final style = zHomeText(size: u(30), color: c.ink, height: 1.5);
    return Padding(
      padding: EdgeInsets.fromLTRB(u(37), u(24), u(37), 0),
      child: BeautyCard(
        key: const Key('salon-about'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (detail.salon.address != null) Text(detail.salon.address!, style: style),
          SizedBox(height: u(16)),
          for (var day = 1; day <= 7; day++)
            Row(children: [
              // 2024-01-01 was a Monday: only the weekday name is used.
              Expanded(child: Text(weekdayShort(s.lang, DateTime(2024, 1, day)), style: style)),
              Text(detail.hours.where((h) => h.weekday == day).map((h) => '${h.start} – ${h.end}').firstOrNull ?? s['beDayOff'], style: style),
            ]),
        ]),
      ),
    );
  }
}
