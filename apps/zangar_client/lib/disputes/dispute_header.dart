import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart' show DisputeReason;
import '../account/account_widgets.dart' show cardShadow;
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
        DecoratedBox(
          decoration: ShapeDecoration(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusCard)), shadows: cardShadow),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (why != null) _Line(label: s['thReason'], child: Text(why, textAlign: TextAlign.end, style: ZV31Text.bodyStrong.copyWith(color: z.ink))),
                _Line(label: s['thStatus'], child: Text(statusLabel, key: const Key('dispute-status'), textAlign: TextAlign.end, style: ZV31Text.bodyStrong.copyWith(color: z.ink))),
                // Not on the frame: which order the report is about.
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text('$serviceTitle · ${s['orNumber'].replaceAll('{n}', orderNumber)}', key: const Key('dispute-service'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ),
              ]),
            ),
          ),
        ),
        if (resolution != null && resolution!.isNotEmpty) ...[
          ZV31SectionHeader(title: s['fbDecision']),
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

/// A label with its value at the end (the summary lines of 127:104020).
class _Line extends StatelessWidget {
  const _Line({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          spacing: 12,
          children: [
            Text(label, style: ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted)),
            Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: child)),
          ],
        ),
      );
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
