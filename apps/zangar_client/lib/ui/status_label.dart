import '../booking/models.dart';
import 'strings.dart';

/// The plain-language status of an order (notifications and other short mentions).
String statusLabel(Strings s, BookingStatus st) => switch (st) {
  BookingStatus.pending => s['statusPending'],
  BookingStatus.confirmed => s['statusConfirmed'],
  BookingStatus.declined => s['statusDeclined'],
  BookingStatus.cancelled => s['statusCancelled'],
  BookingStatus.assigned => s['statusAssigned'],
  BookingStatus.accepted => s['statusAccepted'],
  BookingStatus.enRoute => s['statusEnRoute'],
  BookingStatus.arrived => s['statusArrived'],
  BookingStatus.inProgress => s['statusInProgress'],
  BookingStatus.completed => s['statusCompleted'],
};
