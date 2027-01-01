enum DisputeStatus { open, resolved, rejected, cancelled }

/// A dispute on an order (the customer's or the company's) and Control's decision, as the partner sees it (no customer identity).
class OrderDispute {
  const OrderDispute({
    this.id = '',
    required this.reason,
    required this.description,
    required this.status,
    this.resolution,
    required this.createdAt,
    this.resolvedAt,
    this.openedBy,
  });
  final String id;
  final String reason; // price | quality | no_show | damage | other
  final String description;
  final DisputeStatus status;
  final String? resolution;
  final DateTime createdAt;
  final DateTime? resolvedAt;

  /// consumer | business; null when the server does not say.
  final String? openedBy;
}
