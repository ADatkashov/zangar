import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart' show DisputeReason;
import '../orders/order_parts.dart';
import '../ui/feedback_section.dart' show reasonLabel;
import '../ui/strings.dart';

class DisputeHeader extends StatelessWidget {
  const DisputeHeader({
    super.key,
    required this.serviceTitle,
    required this.orderNumber,
    this.imageUrl,
    required this.status,
    required this.reason,
    this.resolution,
  });
  final String serviceTitle;
  final String orderNumber;
  final String? imageUrl;
  final String status;
  final String reason;
  final String? resolution;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final (Color fg, Color bg) = switch (status) {
      'resolved' => (z.successFg, z.successBg),
      'rejected' => (z.dangerFg, z.dangerBg),
      'cancelled' => (z.inkMuted, z.surfaceAlt),
      _ => (z.warningFg, z.warningBg),
    };
    final statusLabel = switch (status) {
      'resolved' => s['fbDisputeResolved'],
      'rejected' => s['fbDisputeRejected'],
      'cancelled' => s['fbDisputeCancelled'],
      _ => s['fbDisputeOpen'],
    };
    final why = disputeReasonLabel(s, reason);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                key: const Key('dispute-status'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(z.radiusTag)),
                child: Text(statusLabel, style: ZV31Text.microStrong.copyWith(color: fg)),
              ),
              const SizedBox(height: 8),
              Text(serviceTitle, key: const Key('dispute-service'), style: ZV31Text.subtitle.copyWith(color: z.ink)),
              Text(s['orNumber'].replaceAll('{n}', orderNumber), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              if (why != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(why, style: ZV31Text.body.copyWith(color: z.ink))),
            ]),
          ),
        ),
        if (resolution != null && resolution!.isNotEmpty) ...[
          OrderHeading(s['fbDecision']),
          Container(
            key: const Key('dispute-resolution'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: z.primarySoft, borderRadius: BorderRadius.circular(z.radiusCard)),
            child: Text(resolution!, style: ZV31Text.body.copyWith(color: z.ink)),
          ),
        ],
      ]),
    );
  }
}

/// The dispute reason as the existing copy (`reasonLabel` works on the typed enum); the brief carries
/// the wire name (`no_show`), the typed model the enum name (`noShow`) — both are accepted.
String? disputeReasonLabel(Strings s, String wire) {
  final r = switch (wire) {
    'price' => DisputeReason.price,
    'quality' => DisputeReason.quality,
    'noShow' || 'no_show' => DisputeReason.noShow,
    'damage' => DisputeReason.damage,
    'other' => DisputeReason.other,
    _ => null,
  };
  return r == null ? null : reasonLabel(s, r);
}
