import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay;
import 'beauty_text.dart';
import 'beauty_ui.dart';

enum SalonTab { services, masters, reviews, about }

/// The outlined tab pills of the salon.
class SalonTabBar extends StatelessWidget {
  const SalonTabBar({super.key, required this.current, required this.onSelected});
  final SalonTab current;
  final ValueChanged<SalonTab> onSelected;

  static const _labels = {SalonTab.services: 'beTabServices', SalonTab.masters: 'beTabMasters', SalonTab.reviews: 'beTabReviews', SalonTab.about: 'beTabAbout'};

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Row(spacing: 6, children: [
        for (final t in SalonTab.values) BeautyChip(key: Key('salon-tab-${t.name}'), label: s[_labels[t]!], selected: t == current, onTap: () => onSelected(t)),
      ]),
    );
  }
}

/// A selectable service row: title, duration and price; the chosen one is tinted and says so.
class ServiceRow extends StatelessWidget {
  const ServiceRow({super.key, required this.offer, required this.selected, required this.onTap});
  final SalonOffer offer;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final description = offer.description ?? '';
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final meta = [if (selected) s['beChosen'], minutesText(s, offer.minutes)].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? z.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(z.radiusControl),
          child: InkWell(
            key: Key('service-${offer.id}'),
            borderRadius: BorderRadius.circular(z.radiusControl),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(offer.title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                    if (description.isNotEmpty) Text(description, maxLines: 2, overflow: TextOverflow.ellipsis, style: muted),
                    Text(meta, style: muted),
                  ]),
                ),
                const SizedBox(width: 12),
                // Wraps under large text instead of squeezing the title out.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(priceText(s, offer.price, from: offer.priceFrom), textAlign: TextAlign.end, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// «Любой свободный» and the salon's specialists as rows; the chosen one is ticked.
class MasterList extends StatelessWidget {
  const MasterList({super.key, required this.masters, required this.selected, required this.onSelected});
  final List<SalonMaster> masters;
  final String? selected;
  final ValueChanged<SalonMaster?> onSelected;

  Widget _row(BuildContext context, Key key, SalonMaster? m, String name) {
    final z = ZV31.of(context);
    final on = selected == m?.id;
    final photo = m?.photoUrl;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        key: key,
        onTap: () => onSelected(m),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(children: [
              if (m == null)
                Container(width: 40, height: 40, decoration: BoxDecoration(color: z.primarySoft, shape: BoxShape.circle), child: Icon(Icons.groups_outlined, size: 20, color: z.onPrimarySoft))
              else if (photo != null)
                BeautyPhoto(url: photo, cacheKey: 'master-${m.id}', radius: 20, width: 40, height: 40, icon: Icons.person_outline_rounded)
              else
                ZV31Avatar(initials: name.characters.take(1).toString()),
              const SizedBox(width: 12),
              Expanded(child: Text(name, style: ZV31Text.subtitle.copyWith(color: z.ink))),
              if (on) Icon(Icons.check_rounded, color: z.primary),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        _row(context, const Key('master-any'), null, Strings.of(context)['beAnyMaster']),
        for (final m in masters) _row(context, Key('master-${m.id}'), m, m.name),
      ]);
}

/// Published reviews of the salon; only what the server returns (reviews carry no author name).
class SalonReviewList extends StatelessWidget {
  const SalonReviewList({super.key, required this.page, required this.failed, required this.onRetry, required this.onMore});
  final PublicReviewPage? page;
  final bool failed;
  final VoidCallback onRetry;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final data = page;
    if (data == null) {
      return failed
          ? BeautyMessage(key: const Key('reviews-error'), icon: Icons.cloud_off_rounded, title: s['beLoadFailed'], action: s['retry'], onAction: onRetry)
          : Padding(padding: const EdgeInsets.all(20), child: ZV31Skeleton(label: s['beTabReviews'], hero: false, rows: 2));
    }
    if (data.items.isEmpty) return BeautyMessage(key: const Key('reviews-empty'), icon: Icons.rate_review_outlined, title: s['beNoReviews']);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        BeautyCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
            for (final r in data.items)
              MergeSemantics(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r.specialistName ?? r.serviceTitle} · ${s['beOutOf'].replaceAll('{n}', '${r.rating}')}', style: ZV31Text.subtitle.copyWith(color: z.ink)),
                  if ((r.comment ?? '').isNotEmpty) Text(r.comment!, style: ZV31Text.body.copyWith(color: z.inkMuted)),
                  Text([if (r.specialistName != null) r.serviceTitle, formatDay(s.lang, r.createdOn)].join(' · '), style: muted),
                ]),
              ),
          ]),
        ),
        if (onMore != null) Center(child: TextButton(key: const Key('reviews-more'), onPressed: onMore, child: Text(s['beMoreReviews']))),
      ]),
    );
  }
}
