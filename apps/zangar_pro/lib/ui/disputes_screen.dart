import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'dispute_details_screen.dart';
import 'dispute_list_card.dart';
import 'live_value.dart';
import 'load_error_state.dart';
import 'strings.dart';

/// Disputes on the specialist's own jobs (refs 64–65). The specialist reads the thread and can
/// post materials/messages; the decision itself stays with ZANGAR support (Control).
class DisputesScreen extends StatefulWidget {
  const DisputesScreen({super.key, required this.api});
  final JobsApi api;

  @override
  State<DisputesScreen> createState() => _DisputesScreenState();
}

class _DisputesScreenState extends State<DisputesScreen> {
  List<ProDispute>? _disputes;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await widget.api.disputes();
      if (!mounted) return;
      setState(() {
        _disputes = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      showRefreshFailed(context, e, _disputes);
      _error = e;
      setState(() => _loading = false);
    }
  }

  static const _topics = {RealtimeTopics.order, RealtimeTopics.chat, RealtimeTopics.notification};

  Future<void> _refresh() async {
    if (_loading) return;
    final d = await widget.api.disputes();
    if (mounted && !_loading) {
      setState(() {
        _disputes = d;
        _error = null;
      });
    }
  }

  (ZStatusKind, String) _badge(Strings s, String status) => switch (status) {
    'resolved' => (ZStatusKind.success, s['disputeResolved']),
    'rejected' => (ZStatusKind.declined, s['disputeRejected']),
    'cancelled' => (ZStatusKind.neutral, s['disputeCancelled']),
    _ => (ZStatusKind.pending, s['disputeOpen']),
  };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return RealtimeRefresh(
      topics: _topics,
      onRefresh: _refresh,
      child: Scaffold(
        appBar: AppBar(title: Text(s['disputesTitle'])),
        body: _body(s, t, z),
      ),
    );
  }

  Widget _body(Strings s, TextTheme t, ZangarColors z) {
    if (_loading && _disputes == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: ZSpace.md),
              child: ZSkeleton(height: 96),
            ),
        ],
      );
    }
    if (_error != null && _disputes == null) {
      return ProLoadErrorState(
        key: const Key('disputes-error'),
        error: _error!,
        onRetry: _load,
      );
    }
    final disputes = _disputes ?? const <ProDispute>[];
    if (disputes.isEmpty) {
      return ZEmptyState(
        key: const Key('disputes-empty'),
        title: s['noDisputesTitle'],
        message: s['noDisputesBody'],
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.md),
            child: Text(
              s['disputesSubtitle'],
              textAlign: TextAlign.center,
              style: t.bodyLarge,
            ),
          ),
          for (final d in disputes)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: DisputeListCard(
                key: Key('dispute-${d.id}'),
                dispute: d,
                badgeKind: _badge(s, d.status).$1,
                badgeLabel: _badge(s, d.status).$2,
                onTap: () => _open(d),
              ),
            ),
        ],
      ),
    );
  }

  void _open(ProDispute d) {
    final s = Strings.of(context);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LiveValue<ProDispute>(
          initial: d,
          topics: _topics,
          load: () async => (await widget.api.disputes()).where((x) => x.id == d.id).firstOrNull,
          builder: (_, current) {
            final badge = _badge(s, current.status);
            return DisputeDetailsScreen(
              api: widget.api,
              dispute: current,
              badgeKind: badge.$1,
              badgeLabel: badge.$2,
            );
          },
        ),
      ),
    );
  }
}
