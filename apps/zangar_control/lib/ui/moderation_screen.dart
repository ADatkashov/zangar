import 'package:material_ui/material_ui.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../applications/applications_api.dart';
import '../reviews/reviews_api.dart';
import '../specialists/specialist_requests_api.dart';
import '../applications/applications_screen.dart';
import 'moderation_company_view.dart';
import 'moderation_review_view.dart';
import 'moderation_specialist_view.dart';
import 'review_v31_parts.dart';
import 'strings.dart';

/// Everything waiting for an operator's decision (V3.1 frames 127:246063, 127:246117, 127:246153): partner
/// applications, specialist connection requests and reviews that are not published. A queue is offered only when its
/// client is wired. Services have no approval step on the server, so there is no queue for them.
class ModerationScreen extends StatefulWidget {
  const ModerationScreen({super.key, this.applications, this.specialists, this.reviews, this.askReason = false});
  final ApplicationsApi? applications;
  final SpecialistRequestsApi? specialists;
  final ReviewsApi? reviews;

  /// The server with review insights records an optional reason for a publication.
  final bool askReason;

  @override
  State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> {
  String? _queue;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final queues = {
      if (widget.applications != null && AccessScope.can(context, Perm.partnersManage)) 'partners': s['modPartners'],
      if (widget.specialists != null) 'specialists': s['modSpecialists'],
      if (widget.reviews != null) 'reviews': s['modReviews'],
    };
    final queue = queues.containsKey(_queue) ? _queue! : queues.keys.first;
    final tabs = [
      for (final e in queues.entries)
        V31Chip(key: Key('mod-${e.key}'), label: e.value, active: e.key == queue, onTap: () => setState(() => _queue = e.key)),
    ];
    return Scaffold(
      body: switch (queue) {
        'partners' => CompanyModerationView(
          api: widget.applications!,
          tabs: tabs,
          allList: (_) => ApplicationsScreen(api: widget.applications!, queue: false),
        ),
        'specialists' => SpecialistModerationView(key: const Key('mod-specialist-queue'), api: widget.specialists!, tabs: tabs),
        _ => ReviewModerationView(api: widget.reviews!, askReason: widget.askReason, tabs: tabs),
      },
    );
  }
}
