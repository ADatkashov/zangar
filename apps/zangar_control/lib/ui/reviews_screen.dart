import 'package:material_ui/material_ui.dart';

import '../partners/partners_api.dart';
import '../reviews/reviews_api.dart';
import '../shell/control_backends.dart';
import 'localization/wire_strings.dart';
import 'phone_queue.dart';
import 'review_analytics_view.dart';
import 'review_complaints_view.dart';
import 'review_v31_parts.dart';
import 'reviews_queue_view.dart';

export 'reviews_queue_view.dart' show ReviewsQueueView;

/// Reviews section (frames 127:249337, 127:249390): the moderation queue plus, when the insights client is wired, the
/// complaints of businesses and the rating analytics as tabs. Without the client it is the bare moderation queue.
class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key, required this.api, this.partners, this.onGoHome, this.onGoSettings});
  final ReviewsApi api;
  final PartnersApi? partners;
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
    final queue = ReviewsQueueView(
      api: widget.api,
      insights: insights,
      partners: widget.partners,
      onGoHome: widget.onGoHome,
      onGoSettings: widget.onGoSettings,
      onComplaints: insights == null ? null : () => setState(() => _tab = 1),
      onAnalytics: insights == null ? null : () => setState(() => _tab = 2),
    );
    if (insights == null) return queue;
    final w = WireStrings.of(context);
    final tabs = [
      for (final (i, key) in [(0, 'rvTabQueue'), (1, 'rvTabComplaints'), (2, 'rvTabAnalytics')])
        V31Chip(label: w[key], active: _tab == i, onTap: () => setState(() => _tab = i)),
    ];
    return SafeArea(
      key: const Key('reviews-hub'),
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The queue keeps its own filters under the tabs; the other two views share the row with theirs.
          // On a phone the queue has one chip row that holds the other views too (Figma 127:252123).
          if (_tab == 0 && !phoneQueue(context)) V31ChipRow(children: tabs),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                queue,
                if (_tab == 1) ReviewComplaintsView(api: insights, tabs: tabs) else const SizedBox.shrink(),
                if (_tab == 2) ReviewAnalyticsView(api: insights, tabs: tabs) else const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
