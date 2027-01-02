import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';

class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key, required this.api});
  final BeautyApi api;

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  bool _published = true;

  static double _average(List<SalonReview> reviews) => reviews.fold(0, (sum, r) => sum + r.rating) / reviews.length;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    return BeautyPage(
      title: s['reviews'],
      body: BeautyLoad<List<SalonReview>>(
        key: ValueKey(_published),
        load: () => widget.api.reviews(published: _published),
        builder: (context, reviews, _) => BeautyList(children: [
          // A list as long as the server's cap may be cut: no average then.
          if (_published && reviews.length < BeautyApi.listCap && reviews.isNotEmpty)
            SalonStat(
              s['avgRating'],
              _average(reviews).toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ','),
              key: const Key('rating-summary'),
              note: s.count('reviewWord', reviews.length),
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
                    if (r.comment != null) Text(r.comment!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                  ]),
                ),
            ]),
        ]),
      ),
    );
  }
}
