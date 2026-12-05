/// Server state machine as the business sees it (services/home-services/api/openapi.yaml, `PartnerBookingRequest`).
/// The app never sets a status itself: it calls an action and shows what the server answers.
enum OrderStatus { pending, confirmed, declined, cancelled, assigned, accepted, enRoute, arrived, inProgress, completed }

enum OrderAction { confirm, decline, cancel }

class Order {
  const Order({
    required this.id,
    required this.status,
    required this.serviceTitle,
    required this.slot,
    required this.street,
    required this.apartment,
    this.note,
    required this.version,
    this.specialistId,
    this.specialistName,
  });

  final String id;
  final OrderStatus status;
  final String serviceTitle;

  /// Almaty wall clock (the wire carries an offset; shown as the local time of the job).
  final DateTime slot;
  final String street;
  final String apartment;
  final String? note;
  final int version;
  final String? specialistId;
  final String? specialistName;

  String get address => apartment.isEmpty || apartment == '-' ? street : '$street, $apartment';

  bool get isOpen => status != OrderStatus.declined && status != OrderStatus.cancelled && status != OrderStatus.completed;

  /// Mirrors the server table; the server stays the authority (409 invalid_state).
  bool get canDecide => status == OrderStatus.pending;
  bool get canAssign => const {OrderStatus.confirmed, OrderStatus.assigned, OrderStatus.accepted}.contains(status);
  bool get canCancel => const {
        OrderStatus.pending,
        OrderStatus.confirmed,
        OrderStatus.assigned,
        OrderStatus.accepted,
        OrderStatus.enRoute,
      }.contains(status);
}

class Specialist {
  const Specialist({required this.id, required this.name, required this.linked, required this.active});
  final String id;
  final String name;

  /// A Keycloak account is linked (only Control can link); an unlinked specialist cannot see jobs in the Pro app.
  final bool linked;
  final bool active;
}

class OrdersApiException implements Exception {
  const OrdersApiException(this.status, this.code, [this.correlationId]);
  final int status;
  final String code;
  final String? correlationId;

  bool get notPartner => status == 403 && code == 'not_a_partner';
  bool get invalidState => status == 409 && code == 'invalid_state';
  bool get slotConflict => status == 409 && (code == 'slot_taken' || code == 'specialist_busy');
  bool get notFound => status == 404;

  @override
  String toString() => 'OrdersApiException($status, $code, $correlationId)';
}
