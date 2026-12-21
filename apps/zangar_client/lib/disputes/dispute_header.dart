import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart' show DisputeReason;
import '../checkout/checkout_common.dart' show networkImage;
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
    this.description,
    this.resolution,
  });
  final String serviceTitle;
  final String orderNumber;
  final String? imageUrl;
  final String status;
  final String reason;
  final String? description;
  final String? resolution;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (IconData icon, Color fg, Color bg) = switch (status) {
      'resolved' => (
        Icons.check_circle_rounded,
        dark ? const Color(0xFF6FE0A0) : const Color(0xFF0E7A45),
        dark ? const Color(0xFF12301F) : const Color(0xFFE2F6EA),
      ),
      'rejected' => (
        Icons.cancel_rounded,
        dark ? const Color(0xFFFF9C9C) : const Color(0xFFB3261E),
        dark ? const Color(0xFF3A1717) : const Color(0xFFFCE8E6),
      ),
      'cancelled' => (Icons.remove_circle_outline_rounded, c.hint, c.card),
      _ => (Icons.schedule_rounded, c.accent, c.accentSoft),
    };
    final statusLabel = switch (status) {
      'resolved' => s['fbDisputeResolved'],
      'rejected' => s['fbDisputeRejected'],
      'cancelled' => s['fbDisputeCancelled'],
      _ => s['fbDisputeOpen'],
    };
    final reasonText = _reasonLabelByWire(s, reason);
    return Padding(
      padding: EdgeInsets.fromLTRB(u(40), u(20), u(40), 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(u(28)),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(u(40)),
              border: Border.all(color: c.cardBorder),
            ),
            child: Row(
              children: [
                if (imageUrl != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(u(24)),
                    child: SizedBox(
                      width: u(160),
                      height: u(140),
                      child:
                          networkImage(imageUrl) ?? ColoredBox(color: c.tile),
                    ),
                  ),
                  SizedBox(width: u(24)),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        serviceTitle,
                        key: const Key('dispute-service'),
                        style: zHomeText(
                          size: u(34),
                          weight: FontWeight.w800,
                          color: c.ink,
                          height: 1.2,
                        ),
                      ),
                      SizedBox(height: u(6)),
                      Text(
                        s['orNumber'].replaceAll('{n}', orderNumber),
                        style: zHomeText(size: u(28), color: c.hint),
                      ),
                      if (reasonText != null)
                        Text(
                          s['thDisputeReason'].replaceAll('{r}', reasonText),
                          style: zHomeText(size: u(26), color: c.hint),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: u(16)),
                Container(
                  key: const Key('dispute-status'),
                  padding: EdgeInsets.symmetric(
                    horizontal: u(20),
                    vertical: u(10),
                  ),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(u(28)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: u(32), color: fg),
                      SizedBox(width: u(8)),
                      Flexible(
                        child: Text(
                          statusLabel,
                          style: zHomeText(
                            size: u(24),
                            weight: FontWeight.w800,
                            color: fg,
                            height: 1.15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: u(28)),
          _DisputeStepper(status: status),
          if (description != null && description!.isNotEmpty) ...[
            SizedBox(height: u(28)),
            Text(
              s['thDisputeDescription'],
              style: zHomeText(
                size: u(34),
                weight: FontWeight.w800,
                color: c.ink,
              ),
            ),
            SizedBox(height: u(12)),
            Container(
              key: const Key('dispute-description'),
              width: double.infinity,
              padding: EdgeInsets.all(u(28)),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(u(36)),
                border: Border.all(color: c.cardBorder),
              ),
              child: Text(
                description!,
                style: zHomeText(size: u(30), color: c.ink, height: 1.35),
              ),
            ),
          ],
          if (resolution != null && resolution!.isNotEmpty) ...[
            SizedBox(height: u(28)),
            Text(
              s['fbDecision'],
              style: zHomeText(
                size: u(34),
                weight: FontWeight.w800,
                color: c.ink,
              ),
            ),
            SizedBox(height: u(12)),
            Container(
              key: const Key('dispute-resolution'),
              width: double.infinity,
              padding: EdgeInsets.all(u(28)),
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(u(36)),
              ),
              child: Text(
                resolution!,
                style: zHomeText(size: u(30), color: c.ink, height: 1.35),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The four dispute steps (ref 17). Only facts the server carries are marked done: the dispute
/// exists (opened), a decision exists when resolved/rejected, and closure when finished/cancelled.
class _DisputeStepper extends StatelessWidget {
  const _DisputeStepper({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final decided = status == 'resolved' || status == 'rejected';
    final done = [true, decided, decided, decided || status == 'cancelled'];
    final labels = [
      s['thStepOpen'],
      s['thStepReview'],
      s['thStepDecision'],
      s['thStepDone'],
    ];
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(40)),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                left: u(70),
                right: u(70),
                child: Container(height: 2, color: c.cardBorder),
              ),
              Row(
                children: [
                  for (var i = 0; i < 4; i++)
                    Expanded(
                      child: Center(
                        child: Container(
                          width: u(56),
                          height: u(56),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: done[i] ? c.accent : c.card,
                            border: Border.all(
                              color: done[i] ? c.accent : c.cardBorder,
                              width: 2,
                            ),
                          ),
                          child: done[i]
                              ? Icon(
                                  Icons.check_rounded,
                                  size: u(34),
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          SizedBox(height: u(10)),
          Row(
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: zHomeText(
                      size: u(23),
                      weight: done[i] ? FontWeight.w800 : FontWeight.w500,
                      color: done[i] ? c.ink : c.hint,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The dispute reason as the existing copy (`reasonLabel` works on the typed enum); the brief carries
/// the wire name (`no_show`), the typed model the enum name (`noShow`) — both are accepted.
String? _reasonLabelByWire(Strings s, String wire) {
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
