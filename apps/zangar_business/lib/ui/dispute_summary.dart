import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'dispute_labels.dart';
import 'strings.dart';
import 'v31_company_kit.dart';

/// The status badge and the facts of one dispute (BZ-V3-119/120), with Control's decision once there is one.
class DisputeSummary extends StatelessWidget {
  const DisputeSummary({
    super.key,
    required this.status,
    required this.serviceTitle,
    required this.priceLabel,
    required this.reason,
    required this.description,
    required this.createdAt,
    required this.resolution,
    required this.resolvedAt,
    this.openedBy,
  });

  final DisputeStatus status;
  final String serviceTitle;
  final String? priceLabel;
  final String reason;
  final String description;
  final DateTime createdAt;
  final String? resolution;
  final DateTime? resolvedAt;
  final String? openedBy;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final decision = resolution?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ZStatusBadge(key: const Key('dispute-status-banner'), kind: disputeStatusKind(status), label: disputeStatusLabel(s, status)),
        ),
        const SizedBox(height: 6),
        if (serviceTitle.isNotEmpty) V31Fact(s['disputeService'], serviceTitle, valueKey: const Key('dispute-service-title')),
        if (priceLabel != null) V31Fact(s['payAmount'], priceLabel!, valueKey: const Key('dispute-price')),
        const SizedBox(height: 12),
        // What the dispute is about opens the thread, as the opener's first message.
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: openedBy == 'business' ? z.primarySoft : z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [?disputeOpenerLabel(s, openedBy), formatDayTime(s, createdAt)].join(' · '),
                key: const Key('dispute-opened-by'),
                style: ZV31Text.captionStrong.copyWith(color: z.inkMuted),
              ),
              const SizedBox(height: 4),
              Text(description.trim().isEmpty ? reason : description.trim(), key: const Key('dispute-description'), style: ZV31Text.body.copyWith(color: z.ink)),
            ],
          ),
        ),
        if (status != DisputeStatus.open) ...[
          const SizedBox(height: 12),
          Text(s['disputeTabResolution'], style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
          if (resolvedAt != null) V31Note(formatDayTime(s, resolvedAt!)),
          const SizedBox(height: 4),
          if (decision.isNotEmpty)
            Text(decision, key: const Key('dispute-resolution-text'), style: ZV31Text.body.copyWith(color: z.ink))
          else
            KeyedSubtree(key: const Key('dispute-no-resolution'), child: V31Note(s['disputeNoResolution'])),
        ],
      ],
    );
  }
}

/// The closed thread (BZ-V3-120).
class DisputeClosed extends StatelessWidget {
  const DisputeClosed({super.key, required this.status});
  final DisputeStatus status;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: z.primarySoft, borderRadius: BorderRadius.circular(z.radiusControl)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline, size: 20, color: z.onPrimarySoft),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['disputeClosedTitle'], style: ZV31Text.captionStrong.copyWith(color: z.onPrimarySoft)),
                Text(
                  s[status == DisputeStatus.resolved || status == DisputeStatus.open ? 'disputeClosedResolved' : 'disputeClosedOther'],
                  style: ZV31Text.caption.copyWith(color: z.onPrimarySoft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The page: the scrolling dispute with the reply form pinned under it. The form is never taller than most of the
/// page, so with large text it scrolls inside itself.
class DisputeLayout extends StatelessWidget {
  const DisputeLayout({super.key, required this.children, required this.composer, required this.onRefresh});
  final List<Widget> children;
  final Widget? composer;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              key: const Key('dispute-detail'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(v31Gutter, 8, v31Gutter, 16),
              children: children,
            ),
          ),
        ),
        if (composer != null)
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight * .7),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(v31Gutter, 0, v31Gutter, 16), child: composer),
            ),
          ),
      ],
    ),
  );
}
