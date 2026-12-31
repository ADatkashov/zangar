import '../../disputes/dispute_cases_api.dart';
import '../../disputes/models.dart';

DisputeStatus disputeStatusOf(String wire) => switch (wire) {
  'resolved' => DisputeStatus.resolved,
  'rejected' => DisputeStatus.rejected,
  'cancelled' => DisputeStatus.cancelled,
  _ => DisputeStatus.open,
};

/// The dispute a queue row describes; the card loads the full text and payment afterwards.
Dispute disputeFromRow(DisputeCaseRow r) => Dispute(
  id: r.id,
  bookingId: r.bookingId,
  reason: r.reason,
  description: r.descriptionPreview,
  status: disputeStatusOf(r.status),
  createdAt: r.createdAt.toLocal(),
  resolvedAt: r.resolvedAt?.toLocal(),
  orderNumber: r.orderNumber,
  serviceTitle: r.serviceTitle,
  partnerName: r.partnerName,
  specialistName: r.specialistName,
  priceType: r.priceType,
  priceFrom: r.priceFrom,
  currency: r.currency,
);
