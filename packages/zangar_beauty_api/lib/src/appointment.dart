import 'package:zangar_design/zangar_design.dart' show CityTime;

class VisitItem {
  const VisitItem(this.serviceId, this.title, this.priceFrom, this.price, this.minutes, this.buffer);
  final String serviceId;
  final String title;
  final bool priceFrom;
  final int price;
  final int minutes;
  final int buffer;

  static VisitItem fromJson(Map<String, dynamic> j) => VisitItem(j['serviceId'] as String, j['title'] as String,
      j['priceType'] == 'from', j['priceFromTenge'] as int, j['durationMinutes'] as int, j['bufferMinutes'] as int);
}

/// A salon appointment. The client's name and masked phone are present only when the server sends them.
class Appointment {
  const Appointment({
    required this.id,
    required this.number,
    required this.status,
    required this.serviceId,
    required this.title,
    required this.specialistId,
    required this.specialistName,
    required this.priceFrom,
    required this.price,
    required this.minutes,
    required this.start,
    required this.end,
    required this.version,
    required this.cancelReason,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.reviewed,
    required this.items,
    this.clientName,
    this.clientPhoneMasked,
    this.clientContactSource,
    this.source,
    this.promoCode,
    this.discount = 0,
    this.finalPrice,
    this.finalPriceStatus,
    this.agreedPrice,
  });

  /// The salon promo code applied to the visit, and what it takes off [price].
  final String? promoCode;
  final int discount;

  /// The salon's final amount for a "from" price, before any discount.
  final int? finalPrice;

  /// `proposed`, `accepted` or `declined`; null until the salon proposes an amount.
  final String? finalPriceStatus;

  /// The last amount the client accepted; a newer proposal or a refusal leaves it in force.
  final int? agreedPrice;

  /// The client has an amount to answer; an unanswered one lapses when the visit is completed.
  bool get finalPriceWaiting => finalPriceStatus == 'proposed' && status != 'completed' && status != 'cancelled' && status != 'no_show';

  /// What is due to the salon: the agreed amount, else the booked price, less the discount.
  int get payable => (agreedPrice ?? price) - discount;

  /// `account` (the client's own) or `salon` (typed by the salon, not verified).
  final String? clientContactSource;

  /// `app` or `salon` (entered by the salon).
  final String? source;

  final String? clientName;
  final String? clientPhoneMasked;

  final String id;
  final String number;
  final String status;
  final String serviceId;
  final String title;
  final String? specialistId;
  final String? specialistName;
  final bool priceFrom;
  final int price;
  final int minutes;

  /// City wall clock of the visit.
  final DateTime start;
  final DateTime end;
  final int version;
  final String? cancelReason;
  final String paymentStatus;
  final String? paymentMethod;
  final bool reviewed;
  final List<VisitItem> items;

  String get fullTitle => items.length > 1 ? items.map((i) => i.title).join(' + ') : title;

  static const closed = {'completed', 'cancelled', 'declined', 'no_show'};

  static Appointment fromJson(Map<String, dynamic> j) => Appointment(
        id: j['id'] as String,
        number: j['appointmentNumber'] as String,
        status: j['status'] as String,
        serviceId: j['serviceId'] as String,
        title: j['serviceTitle'] as String,
        specialistId: j['specialistId'] as String?,
        specialistName: j['specialistName'] as String?,
        priceFrom: j['priceType'] == 'from',
        price: j['priceFromTenge'] as int,
        minutes: j['durationMinutes'] as int,
        start: CityTime.parse(j['slotStart'] as String),
        end: CityTime.parse(j['slotEnd'] as String),
        version: j['version'] as int,
        cancelReason: j['consumerCancelReason'] as String?,
        paymentStatus: j['paymentStatus'] as String? ?? 'not_selected',
        paymentMethod: j['paymentMethod'] as String?,
        reviewed: j['reviewed'] == true,
        items: [for (final i in j['items'] as List? ?? const []) VisitItem.fromJson(i as Map<String, dynamic>)],
        clientName: j['clientName'] as String?,
        clientPhoneMasked: j['clientPhoneMasked'] as String?,
        clientContactSource: j['clientContactSource'] as String?,
        source: j['source'] as String?,
        promoCode: j['promoCode'] as String?,
        discount: j['discountTenge'] as int? ?? 0,
        finalPrice: j['finalPriceTenge'] as int?,
        finalPriceStatus: j['finalPriceStatus'] as String?,
        agreedPrice: j['agreedPriceTenge'] as int?,
      );
}

class Payment {
  const Payment(this.status, this.method, this.amount, this.rejectionReason, {this.finalPrice, this.finalPriceStatus});
  final String status;
  final String? method;
  final int amount;
  final String? rejectionReason;
  final int? finalPrice;
  final String? finalPriceStatus;

  static Payment fromJson(Map<String, dynamic> j) => Payment(
      j['status'] as String, j['method'] as String?, j['amountTenge'] as int, j['rejectionReason'] as String?,
      finalPrice: j['finalPriceTenge'] as int?, finalPriceStatus: j['finalPriceStatus'] as String?);
}

/// Appointments as far as the server returned them; [truncated] means some are missing.
class AppointmentList {
  const AppointmentList(this.items, {this.truncated = false});
  final List<Appointment> items;
  final bool truncated;
}

/// One appointment event of the salon's feed.
class BeautyEvent {
  const BeautyEvent(this.id, this.appointmentId, this.number, this.title, this.action, this.status, this.at, this.read);
  final int id;
  final String appointmentId;
  final String number;
  final String title;
  final String action;
  final String? status;

  /// City wall clock of the event.
  final DateTime at;
  final bool read;

  static BeautyEvent fromJson(Map<String, dynamic> j) => BeautyEvent(
      j['id'] as int,
      j['appointmentId'] as String,
      j['appointmentNumber'] as String,
      j['serviceTitle'] as String,
      j['action'] as String,
      j['status'] as String?,
      CityTime.parse(j['at'] as String),
      j['read'] == true);
}

class BeautyFeed {
  const BeautyFeed(this.unread, this.items);
  final int unread;
  final List<BeautyEvent> items;

  static BeautyFeed fromJson(Map<String, dynamic> j) =>
      BeautyFeed(j['unread'] as int? ?? 0, [for (final i in j['items'] as List? ?? const []) BeautyEvent.fromJson(i as Map<String, dynamic>)]);
}
