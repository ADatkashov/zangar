import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';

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
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return BeautyPage(
      title: s['reviews'],
      subtitle: widget.specialist?.name,
      body: BeautyLoad<List<SalonReview>>(
        key: ValueKey(_published),
        load: () => widget.api.reviews(published: _published),
        builder: (context, all, _) {
          final only = widget.specialist?.id;
          final reviews = only == null ? all : all.where((r) => r.specialistId == only).toList();
          return BeautyList(children: [
            if (_published && all.length < BeautyApi.listCap && reviews.isNotEmpty)
              SalonStat(
                s['avgRating'],
                ReviewSummaries.average(reviews).toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ','),
                key: const Key('rating-summary'),
                note: '${s['reviewsTotal']}: ${reviews.length}',
              ),
            SalonChips(
              labels: [s['published'], s['moderation']],
              selected: {_published ? 0 : 1},
              onSelected: (i) => setState(() => _published = i == 0),
            ),
            if (reviews.isEmpty)
              SizedBox(height: 240, child: ZEmptyState(title: s['noReviews']))
            else
              SalonDivided([
                for (final r in reviews)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
                      Text('${r.rating} ${s['ofFive']} · ${r.serviceTitle}', style: ZV31Text.subtitle.copyWith(color: z.ink)),
                      if (r.comment != null) Text(r.comment!, style: ZV31Text.body.copyWith(color: z.inkMuted)),
                      Text([?r.specialistName, day(context, r.createdAt)].join(' · '), style: muted),
                    ]),
                  ),
              ]),
          ]);
        },
      ),
    );
  }
}
