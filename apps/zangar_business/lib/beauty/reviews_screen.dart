import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import '../ui/biz_hero.dart';

/// Averages of the published reviews per specialist. The server returns at most [BeautyApi.listCap] reviews, so a full
/// list may be cut and no average is shown then; a failed read shows none either.
class ReviewSummaries {
  const ReviewSummaries(this.reviews);
  final List<SalonReview> reviews;

  static Future<ReviewSummaries> load(BeautyApi api) async {
    try {
      final reviews = await api.reviews(published: true);
      return ReviewSummaries(reviews.length >= BeautyApi.listCap ? const [] : reviews);
    } on BeautyException {
      return const ReviewSummaries([]);
    }
  }

  /// "★ 4,9 · 38" for one specialist, or null without reviews.
  String? label(String specialistId) {
    final own = reviews.where((r) => r.specialistId == specialistId);
    return own.isEmpty ? null : '★ ${average(own).toStringAsFixed(1)} · ${own.length}';
  }

  static double average(Iterable<SalonReview> reviews) => reviews.fold(0, (sum, r) => sum + r.rating) / reviews.length;
}

class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key, required this.api, this.specialist});
  final BeautyApi api;

  /// Narrows the screen to one specialist's reviews.
  final Specialist? specialist;

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  bool _published = true;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return BeautyPage(
      title: s['reviews'],
      subtitle: widget.specialist?.name,
      pills: BeautyPills(
        labels: [s['published'], s['moderation']],
        selected: _published ? 0 : 1,
        onSelected: (i) => setState(() => _published = i == 0),
      ),
      body: BeautyLoad<List<SalonReview>>(
        key: ValueKey(_published),
        load: () => widget.api.reviews(published: _published),
        builder: (context, all, _) {
          final only = widget.specialist?.id;
          final reviews = only == null ? all : all.where((r) => r.specialistId == only).toList();
          if (reviews.isEmpty) return BeautyList(children: [SizedBox(height: 300, child: ZEmptyState(title: s['noReviews']))]);
          return BeautyList(children: [
            if (_published && all.length < BeautyApi.listCap)
              BizHero(key: const Key('rating-summary'), gradient: moneyHeroGradient, children: [
                Text('${s['avgRating']} · ${s['ratingCount']}: ${reviews.length}',
                    style: TextStyle(color: Colors.white.withValues(alpha: .75))),
                Text('${ReviewSummaries.average(reviews).toStringAsFixed(1)} / 5',
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                Text('★' * ReviewSummaries.average(reviews).round(), style: const TextStyle(fontSize: 18)),
              ]),
            for (final r in reviews)
              BeautyCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text('★' * r.rating + '☆' * (5 - r.rating),
                          semanticsLabel: '${r.rating}/5', style: const TextStyle(color: Color(0xFFD97706))),
                    ),
                    Text(day(context, r.createdAt), style: t.bodySmall?.copyWith(color: z.muted)),
                  ]),
                  Text([r.serviceTitle, ?r.specialistName].join(' · '), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  if (r.comment != null) Text(r.comment!),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}
