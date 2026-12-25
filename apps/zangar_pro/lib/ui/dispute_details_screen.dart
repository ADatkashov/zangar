import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'strings.dart';
import 'thread_view.dart';

/// Ref 65 dispute details: order card, reason, support decision, the message
/// thread and the review-status stepper (in the mock's order). Not rendered
/// because the Pro contract has no field for them: dispute participants (client
/// identity is hidden), dispute materials/photos and the add-materials /
/// contact-support actions.
class DisputeDetailsScreen extends StatelessWidget {
  const DisputeDetailsScreen({
    super.key,
    required this.api,
    required this.dispute,
    required this.badgeKind,
    required this.badgeLabel,
  });

  final JobsApi api;
  final ProDispute dispute;
  final ZStatusKind badgeKind;
  final String badgeLabel;

  String _reasonText(Strings s, String reason) => switch (reason) {
    'price' ||
    'quality' ||
    'no_show' ||
    'damage' ||
    'other' => s['disputeReasonText_$reason'],
    _ => s['disputeReason'],
  };

  /// Calendar line of the order card (ref 65), drawn only when the API gave `slot`.
  Widget? _slotLine(Strings s, TextTheme t, ZangarColors z) {
    final slot = dispute.slot;
    if (slot == null) return null;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(Icons.calendar_today_outlined, size: 16, color: z.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              formatWhen(s.lang, slot.toLocal())
                  .replaceFirst(',', ' ${slot.toLocal().year},'),
              key: const Key('dispute-slot'),
              style: t.bodyMedium?.copyWith(color: z.muted),
            ),
          ),
        ],
      ),
    );
  }

  /// Ref 65 review-status stepper, derived from the server status only (no invented timestamps):
  /// created is always done, review is current while open, all steps done once decided.
  Widget _statusSteps(Strings s, TextTheme t, ZangarColors z, ProDispute d) {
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final d = dispute;
    final open = d.status == 'open';
    return Scaffold(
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
                  child: Icon(Icons.build_outlined, color: z.primary, size: 24),
                );
                final title = Text(
                  d.orderNumber == null
                      ? d.serviceTitle
                      : s['orderNumberTitle'].replaceAll('{n}', d.orderNumber!),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                );
                final subtitle = d.orderNumber == null
                    ? null
                    : Text(
                        d.serviceTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(color: z.muted),
                      );
                final badge = ZStatusBadge(kind: badgeKind, label: badgeLabel);
                final slot = _slotLine(s, t, z);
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
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (subtitle != null)
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: constraints.maxWidth * 0.6,
                              ),
                              child: subtitle,
                            ),
                          badge,
                        ],
                      ),
                      ?slot,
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
                        children: [title, ?subtitle, ?slot],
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
                    color: Theme.of(context).brightness == Brightness.dark
                        ? ProPalette.dangerTintDark
                        : ProPalette.dangerTintLight,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.warning_amber, color: z.danger, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _reasonText(s, d.reason),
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
          ThreadView(
            titleKey: 'disputeThread',
            load: () => api.disputeMessages(d.id),
            post: (id, body) async {
              await api.postDisputeMessage(d.id, id, body);
            },
            readOnly: !open,
          ),
          const SizedBox(height: ZSpace.md),
          _statusSteps(s, t, z, d),
        ],
      ),
    );
  }
}
