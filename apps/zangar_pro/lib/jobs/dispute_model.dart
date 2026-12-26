import 'package:zangar_design/zangar_design.dart';

/// A dispute on one of this specialist's jobs.
class ProDispute {
  const ProDispute({
    required this.id,
    required this.bookingId,
    this.orderNumber,
    required this.serviceTitle,
    this.slot,
    required this.reason,
    required this.description,
    required this.status,
    this.resolution,
    required this.createdAt,
    this.resolvedAt,
  });
  final String id;
  final String bookingId;
  final String? orderNumber;
  final String serviceTitle;

  /// Booked slot start from the API (`slot`), absent on older payloads.
  final DateTime? slot;
  final String reason;
  final String description;
  final String status;
  final String? resolution;
  final DateTime createdAt;
  final DateTime? resolvedAt;

  bool get isOpen => status == 'open';

  /// Parses one `ProDispute` of the API (services/home-services/api/openapi.yaml).
  factory ProDispute.fromJson(Map<String, dynamic> j) => ProDispute(
    id: j['id'] as String,
    bookingId: j['bookingId'] as String,
    orderNumber: j['orderNumber'] as String?,
    serviceTitle: j['serviceTitle'] as String,
    slot: CityTime.tryParse(j['slot'] as String?),
    reason: j['reason'] as String,
    description: j['description'] as String,
    status: j['status'] as String,
    resolution: j['resolution'] as String?,
    createdAt: CityTime.parse(j['createdAt'] as String),
    resolvedAt: j['resolvedAt'] == null
        ? null
        : CityTime.parse(j['resolvedAt'] as String),
  );
}
