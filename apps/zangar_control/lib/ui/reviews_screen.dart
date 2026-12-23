import 'package:material_ui/material_ui.dart';

import '../reviews/reviews_api.dart';
import '../shell/control_backends.dart';
import 'admins/admin_parts.dart' show TopTab;
import 'localization/wire_strings.dart';
import 'review_analytics_view.dart';
import 'review_complaints_view.dart';
import 'reviews_queue_view.dart';

export 'reviews_queue_view.dart' show ReviewsQueueView;

/// Reviews section (slots 076-080): the moderation queue plus, when the insights client is wired, the complaints of businesses
/// (079) and the rating analytics (080) as tabs. Without the client it is the bare moderation queue.
class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key, required this.api, this.onGoHome, this.onGoSettings});
  final ReviewsApi api;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final insights = ControlBackends.maybeOf(context)?.reviewInsights;
    final queue = ReviewsQueueView(api: widget.api, insights: insights, onGoHome: widget.onGoHome, onGoSettings: widget.onGoSettings);
    if (insights == null) return queue;
    final w = WireStrings.of(context);
    return Column(
      key: const Key('reviews-hub'),
      children: [
        SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final (i, key) in [(0, 'rvTabQueue'), (1, 'rvTabComplaints'), (2, 'rvTabAnalytics')])
                  TopTab(label: w[key], selected: _tab == i, onTap: () => setState(() => _tab = i)),
              ],
            ),
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _tab,
            children: [
              queue,
              if (_tab == 1) ReviewComplaintsView(api: insights) else const SizedBox.shrink(),
              if (_tab == 2) ReviewAnalyticsView(api: insights) else const SizedBox.shrink(),
            ],
          ),
        ),
      ],
    );
  }
}
