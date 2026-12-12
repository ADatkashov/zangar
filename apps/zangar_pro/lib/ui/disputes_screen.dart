import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'strings.dart';
import 'thread_view.dart';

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
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  (ZStatusKind, String) _badge(Strings s, String status) => switch (status) {
    'resolved' => (ZStatusKind.success, s['disputeResolved']),
    'rejected' => (ZStatusKind.declined, s['disputeRejected']),
    'cancelled' => (ZStatusKind.neutral, s['disputeCancelled']),
    _ => (ZStatusKind.pending, s['disputeOpen']),
  };

  String _reasonLabel(Strings s, String reason) => switch (reason) {
    'price' => s['priceTitle'],
    'quality' => s['critQuality'],
    'no_show' => s['sEnRoute'],
    'damage' => s['reportProblem'],
    _ => s['disputeReason'],
  };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['disputesTitle'])),
      body: _body(s, t, z),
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
      return ZErrorState(
        key: const Key('disputes-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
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
          for (final d in disputes)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ZCard(
                key: Key('dispute-${d.id}'),
                onTap: () => _open(d),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: ZSpace.sm,
                      runSpacing: ZSpace.xs,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          '${s['orderNumberLabel']} №${d.orderNumber ?? ''} · ${d.serviceTitle}',
                          style: t.titleMedium,
                        ),
                        ZStatusBadge(
                          kind: _badge(s, d.status).$1,
                          label: _badge(s, d.status).$2,
                        ),
                      ],
                    ),
                    const SizedBox(height: ZSpace.xs),
                    Text(
                      d.description,
                      style: t.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: ZSpace.xs),
                    Text(
                      '${_reasonLabel(s, d.reason)} · ${formatWhen(s.lang, d.createdAt)}',
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _open(ProDispute d) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final open = d.status == 'open';
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(s['disputeDetailsTitle'])),
          body: ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              ZCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: ZSpace.sm,
                      runSpacing: ZSpace.xs,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          '${s['orderNumberLabel']} №${d.orderNumber ?? ''} · ${d.serviceTitle}',
                          style: t.titleMedium,
                        ),
                        ZStatusBadge(
                          kind: _badge(s, d.status).$1,
                          label: _badge(s, d.status).$2,
                        ),
                      ],
                    ),
                    const SizedBox(height: ZSpace.sm),
                    Text(s['disputeReason'], style: t.titleSmall),
                    Text(_reasonLabel(s, d.reason), style: t.bodyMedium),
                    const SizedBox(height: ZSpace.sm),
                    Text(d.description, style: t.bodyLarge),
                    if (d.resolution != null &&
                        d.resolution!.trim().isNotEmpty) ...[
                      const Divider(height: ZSpace.lg),
                      Text(s['supportReply'], style: t.titleSmall),
                      Text(d.resolution!, style: t.bodyMedium),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.md),
              Text(
                s['disputeDecidedByControl'],
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
              const SizedBox(height: ZSpace.md),
              ThreadView(
                load: () => widget.api.disputeMessages(d.id),
                post: (id, body) async {
                  await widget.api.postDisputeMessage(d.id, id, body);
                },
                readOnly: !open,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
