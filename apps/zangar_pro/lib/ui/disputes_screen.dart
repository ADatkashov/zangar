import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_chrome.dart';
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
                    // Ref 64: order number as the title, status pill top-right.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            d.orderNumber == null
                                ? d.serviceTitle
                                : '${s['orderNumberLabel']} №${d.orderNumber}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleMedium,
                          ),
                        ),
                        const SizedBox(width: ZSpace.sm),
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
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 16,
                          color: z.muted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          formatWhen(s.lang, d.createdAt),
                          style: t.bodySmall?.copyWith(color: z.muted),
                        ),
                        const Spacer(),
                        Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: z.muted,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Ref 65 review-status stepper, derived from the server status only (no invented timestamps):
  /// created is always done, review is current while open, all steps done once decided.
  Widget _disputeStatusSteps(
    Strings s,
    TextTheme t,
    ZangarColors z,
    ProDispute d,
  ) {
    final decided = d.status != 'open';
    Widget marker(int state) {
      if (state == 0) {
        return Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(color: z.primary, shape: BoxShape.circle),
          child: const Icon(Icons.check, color: Colors.white, size: 16),
        );
      }
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: state == 1 ? z.primary : z.outline,
            width: 2,
          ),
        ),
        child: Center(
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: state == 1 ? z.primary : z.outline,
              shape: BoxShape.circle,
            ),
          ),
        ),
      );
    }

    Widget step(String title, String? sub, int state, bool last) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            marker(state),
            if (!last)
              Container(
                width: 2,
                height: 18,
                color: state == 0 ? z.primary : z.outline,
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: t.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: state == 2 ? z.muted : z.ink,
                ),
              ),
              if (sub != null)
                Text(sub, style: t.bodySmall?.copyWith(color: z.muted)),
              if (!last) const SizedBox(height: 4),
            ],
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s['disputeStatusTitle'],
          style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: ZSpace.xs),
        ZCard(
          child: Column(
            children: [
              step(
                s['disputeStepCreated'],
                formatWhen(s.lang, d.createdAt),
                0,
                false,
              ),
              step(
                s['disputeStepReview'],
                decided ? null : s['disputeDecidedByControl'],
                decided ? 0 : 1,
                false,
              ),
              step(
                s['disputeStepDecision'],
                d.resolution != null && d.resolution!.trim().isNotEmpty
                    ? d.resolution
                    : null,
                decided ? 0 : 2,
                true,
              ),
            ],
          ),
        ),
      ],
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
          appBar: proSubAppBar(context, s['disputeDetailsTitle']),
          body: ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              // Ref 65 order card: icon tile, order number + service, status badge.
              ZCard(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final tile = Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: ProPalette.tile(
                          Theme.of(context).brightness == Brightness.dark,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.build_outlined,
                        color: z.primary,
                        size: 24,
                      ),
                    );
                    final title = Text(
                      d.orderNumber == null
                          ? d.serviceTitle
                          : s['orderNumberTitle'].replaceAll(
                              '{n}',
                              d.orderNumber!,
                            ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    );
                    final subtitle = d.orderNumber == null
                        ? null
                        : Text(
                            d.serviceTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium?.copyWith(color: z.muted),
                          );
                    final badge = ZStatusBadge(
                      kind: _badge(s, d.status).$1,
                      label: _badge(s, d.status).$2,
                    );
                    // Narrow phones: the badge drops to the subtitle line (see reviews).
                    if (constraints.maxWidth < 380) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              tile,
                              const SizedBox(width: 12),
                              Expanded(child: title),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(child: subtitle ?? const SizedBox.shrink()),
                              badge,
                            ],
                          ),
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        tile,
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [title, ?subtitle],
                          ),
                        ),
                        const SizedBox(width: 8),
                        badge,
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: ZSpace.md),
              Text(
                s['disputeReason'],
                style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: ZSpace.xs),
              ZCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color:
                            Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF3A1A20)
                            : const Color(0xFFFDE6E4),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.warning_amber,
                        color: z.danger,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _reasonLabel(s, d.reason),
                            style: t.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(d.description, style: t.bodyMedium),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (d.resolution != null && d.resolution!.trim().isNotEmpty) ...[
                const SizedBox(height: ZSpace.md),
                Text(
                  s['supportReply'],
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: ZSpace.xs),
                ZCard(child: Text(d.resolution!, style: t.bodyMedium)),
              ],
              const SizedBox(height: ZSpace.md),
              _disputeStatusSteps(s, t, z, d),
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
