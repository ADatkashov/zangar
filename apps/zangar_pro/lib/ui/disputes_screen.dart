import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'dispute_details_screen.dart';
import 'live_value.dart';
import 'load_error_state.dart';
import 'pro_comms_page.dart';
import 'strings.dart';

/// V3.1 «Мои споры» (`127:204048`): disputes on the specialist's own jobs. The specialist reads the thread and can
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

  (ZV31Tone, String) _badge(Strings s, String status) => switch (status) {
    'resolved' => (ZV31Tone.success, s['disputeResolved']),
    'rejected' => (ZV31Tone.danger, s['disputeRejected']),
    'cancelled' => (ZV31Tone.neutral, s['disputeCancelled']),
    _ => (ZV31Tone.warning, s['disputeOpen']),
  };

  String _title(Strings s, ProDispute d) =>
      d.orderNumber == null ? d.serviceTitle : '№${d.orderNumber} · ${d.serviceTitle}';

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RealtimeRefresh(
      topics: _topics,
      onRefresh: _refresh,
      child: ProCommsPage(title: s['disputesTitle'], body: Builder(builder: (context) => _body(context, s))),
    );
  }

  Widget _body(BuildContext context, Strings s) {
    if (_loading && _disputes == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: const [
          ZSkeleton(height: 72),
          SizedBox(height: 8),
          ZSkeleton(height: 72),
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
      // No V3.1 frame for an empty list: the shared empty state.
      return ListView(
        children: [
          ZV31State.empty(
            key: const Key('disputes-empty'),
            glyph: ZV31Glyph.alert,
            title: s['noDisputesTitle'],
            body: s['noDisputesBody'],
          ),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          for (final d in disputes)
            ZV31ListRow(
              key: Key('dispute-${d.id}'),
              icon: ZV31Glyph.alert,
              title: _title(s, d),
              subtitle: '${_badge(s, d.status).$2} · ${disputeReasonText(s, d.reason)}',
              onTap: () => _open(d),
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
            return DisputeDetailsScreen(api: widget.api, dispute: current, tone: badge.$1, statusLabel: badge.$2);
          },
        ),
      ),
    );
  }
}
