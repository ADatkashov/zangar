import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/ref_card.dart';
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

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return BeautyPage(
      title: s['reviews'],
      pills: BeautyPills(
        labels: [s['published'], s['moderation']],
        selected: _published ? 0 : 1,
        onSelected: (i) => setState(() => _published = i == 0),
      ),
      body: BeautyLoad<List<SalonReview>>(
        key: ValueKey(_published),
        load: () => widget.api.reviews(published: _published),
        builder: (context, reviews, _) {
          if (reviews.isEmpty) return BeautyList(children: [SizedBox(height: 300, child: ZEmptyState(title: s['noReviews']))]);
          return BeautyList(children: [
            for (final r in reviews)
              RefCard(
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
