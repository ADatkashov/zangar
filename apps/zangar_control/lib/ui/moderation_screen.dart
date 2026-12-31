import '../admin/access_scope.dart';
import '../admin/access.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../applications/applications_api.dart';
import '../applications/applications_screen.dart';
import '../realtime/live.dart';
import '../net/server_caps.dart';
import '../reviews/reviews_api.dart';
import '../specialists/specialist_requests_api.dart';
import 'admins/operator_dialogs.dart' show showReasonDialog;
import 'control_tabs.dart';
import 'localization/wire_strings.dart';
import 'paged_view.dart' show LoadFailure;
import 'specialist_requests_view.dart';
import 'strings.dart';
import 'v2_list.dart';
import 'wire_errors.dart';

/// Everything waiting for an operator's decision (Control Design V2): partner applications, specialist connection
/// requests and reviews that are not published. A queue is offered only when its client is wired. Services have no
/// approval step on the server, so there is no queue for them.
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
    final queues = [
      if (widget.applications != null && AccessScope.can(context, Perm.partnersManage)) TabItem('partners', s['modPartners']),
      if (widget.specialists != null) TabItem('specialists', s['modSpecialists']),
      if (widget.reviews != null) TabItem('reviews', s['modReviews']),
    ];
    final queue = queues.any((q) => q.id == _queue) ? _queue! : queues.first.id;
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, 0),
            child: UnderlineTabs(keyPrefix: 'mod-', items: queues, selected: queue, onSelect: (v) => setState(() => _queue = v)),
          ),
          Expanded(
            child: switch (queue) {
              'partners' => _PartnerQueue(api: widget.applications!),
              'specialists' => SpecialistRequestsView(key: const Key('mod-specialist-queue'), api: widget.specialists!),
              _ => _ReviewQueue(api: widget.reviews!, askReason: widget.askReason),
            },
          ),
        ],
      ),
    );
  }
}

Widget _pill(BuildContext context, String label) => ZStatusBadge(kind: ZStatusKind.pending, label: label);

/// The list frame of one queue: spinner, failure with retry, honest empty state.
class _Queue<T> extends StatelessWidget {
  const _Queue({required this.items, required this.error, required this.onReload, required this.card, required this.cap});
  final List<T>? items;

  /// Most records one request returns; reaching it means the queue may hold more than is shown.
  final int cap;
  final Object? error;
  final Future<void> Function() onReload;
  final Widget Function(T item) card;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final list = items;
    if (list == null) {
      return error == null
          ? const Center(child: CircularProgressIndicator())
          : LoadFailure(key: const Key('mod-failed'), error: error!, onRetry: onReload);
    }
    return RefreshIndicator(
      onRefresh: onReload,
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          if (list.length >= cap)
            Padding(
              key: const Key('mod-capped'),
              padding: const EdgeInsets.only(bottom: ZSpace.md),
              child: Text(s['modCapped'].replaceFirst('{n}', '$cap'), style: Theme.of(context).textTheme.bodySmall),
            ),
          if (list.isEmpty)
            ZStateView(key: const Key('mod-empty'), icon: Icons.visibility_outlined, title: s['modEmpty'], message: s['modEmptyBody'])
          else
            for (final item in list) card(item),
        ],
      ),
    );
  }
}

class _PartnerQueue extends StatefulWidget {
  const _PartnerQueue({required this.api});
  final ApplicationsApi api;

  @override
  State<_PartnerQueue> createState() => _PartnerQueueState();
}

class _PartnerQueueState extends State<_PartnerQueue> {
  static const _partnerPage = 100;
  List<ApplicationData>? _items;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      // The server sorts pending applications first, so the largest page holds as many as one request can.
      final all = await widget.api.list(size: _partnerPage);
      if (!mounted) return;
      setState(() {
        _items = [for (final a in all) if (a['status'] == 'SUBMITTED' || a['status'] == 'UNDER_REVIEW') a];
        _error = null;
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RealtimeRefresh(
      topics: LiveTopics.applications,
      onRefresh: _load,
      child: _Queue<ApplicationData>(
        items: _items,
        error: _error,
        onReload: _load,
        cap: _partnerPage,
        card: (a) => DecisionCard(
          key: Key('mod-application-${a['id']}'),
          title: s['modNewPartner'].replaceFirst('{name}', (a['company'] as Map?)?['officialName']?.toString() ?? ''),
          pill: _pill(context, s['application${a['status']}']),
          note: s['modCheckNote'],
          // Approving needs the representative's authority to be confirmed, so the decision is taken on the details.
          actions: [
            FilledButton(
              key: Key('mod-check-${a['id']}'),
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => ApplicationDetailsScreen(api: widget.api, id: a['id'] as String)),
                );
                await _load();
              },
              child: Text(s['modCheck']),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewQueue extends StatefulWidget {
  const _ReviewQueue({required this.api, required this.askReason});
  final ReviewsApi api;
  final bool askReason;

  @override
  State<_ReviewQueue> createState() => _ReviewQueueState();
}

class _ReviewQueueState extends State<_ReviewQueue> {
  List<ControlReview>? _items;
  Object? _error;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.api.list(published: false);
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _publish(ControlReview r) async {
    if (_busy != null) return;
    String? reason;
    if (widget.askReason) {
      reason = await showReasonDialog(
        context,
        title: WireStrings.of(context)['rvReasonPublish'],
        body: r.serviceTitle,
        confirm: Strings.of(context)['modPublish'],
        label: WireStrings.of(context)['spqReason'],
        required: false,
      );
      if (reason == null || !mounted) return;
    }
    setState(() => _busy = r.id);
    try {
      await widget.api.setPublished(r.id, true, reason: (reason ?? '').isEmpty ? null : reason);
      await _load();
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wireErrorText(context, e))));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RealtimeRefresh(
      topics: LiveTopics.everything,
      onRefresh: _load,
      child: _Queue<ControlReview>(
        items: _items,
        error: _error,
        onReload: _load,
        cap: ServerCaps.reviews,
        card: (r) => DecisionCard(
          key: Key('mod-review-${r.id}'),
          title: '${r.serviceTitle} · ${'★' * r.rating}',
          pill: _pill(context, s['modUnpublished']),
          note: [r.partnerName, r.orderNumber, if ((r.comment ?? '').isNotEmpty) r.comment!].join(' · '),
          actions: [
            if (AccessScope.can(context, Perm.disputesResolve))
            FilledButton(
              key: Key('mod-publish-${r.id}'),
              onPressed: _busy != null ? null : () => _publish(r),
              child: Text(s['modPublish']),
            ),
          ],
        ),
      ),
    );
  }
}
