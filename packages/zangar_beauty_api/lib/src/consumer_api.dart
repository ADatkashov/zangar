import 'package:zangar_design/zangar_design.dart' show CityTime;

import 'appointment.dart';
import 'core.dart';
import 'salon.dart';

/// Consumer side of the Beauty service: public salon reads (no account) and the signed-in client's bookings.

double? _num(Object? v) => (v as num?)?.toDouble();

/// A salon in a list: what `GET /public/salons` and the favourites answer.
class SalonCard {
  const SalonCard({
    required this.id,
    required this.name,
    required this.city,
    this.address,
    this.latitude,
    this.longitude,
    this.logoUrl,
    this.photoUrl,
    this.rating,
    this.ratingCount = 0,
    this.minPrice,
    this.categoryCodes = const [],
    this.distanceMeters,
  });

  final String id;
  final String name;
  final String city;
  final String? address;
  final double? latitude;
  final double? longitude;
  final String? logoUrl;
  final String? photoUrl;
  final double? rating;
  final int ratingCount;
  final int? minPrice;
  final List<String> categoryCodes;
  final int? distanceMeters;

  static SalonCard fromJson(Map<String, dynamic> j) => SalonCard(
        id: j['id'] as String,
        name: j['name'] as String,
        city: j['city'] as String,
        address: j['addressText'] as String?,
        latitude: _num(j['latitude']),
        longitude: _num(j['longitude']),
        logoUrl: j['logoUrl'] as String?,
        photoUrl: j['photoUrl'] as String?,
        rating: _num(j['ratingAverage']),
        ratingCount: (j['ratingCount'] as num?)?.toInt() ?? 0,
        minPrice: (j['minPriceTenge'] as num?)?.toInt(),
        categoryCodes: [for (final c in j['categoryCodes'] as List? ?? const []) c as String],
        distanceMeters: (j['distanceMeters'] as num?)?.toInt(),
      );
}

class SalonPage {
  const SalonPage(this.total, this.items, this.hasNext);
  final int total;
  final List<SalonCard> items;
  final bool hasNext;
}

class BeautyCategory {
  const BeautyCategory(this.id, this.code, this.title);
  final String id;
  final String code;
  final String title;

  static BeautyCategory fromJson(Map<String, dynamic> j) =>
      BeautyCategory(j['id'] as String, j['code'] as String, j['title'] as String);
}

/// One bookable service of a salon page.
class SalonOffer {
  const SalonOffer({
    required this.id,
    required this.title,
    this.description,
    this.categoryCode,
    required this.priceFrom,
    required this.price,
    required this.minutes,
    this.imageUrl,
  });

  final String id;
  final String title;
  final String? description;
  final String? categoryCode;
  final bool priceFrom;
  final int price;
  final int minutes;
  final String? imageUrl;

  static SalonOffer fromJson(Map<String, dynamic> j) => SalonOffer(
        id: j['id'] as String,
        title: j['title'] as String,
        description: j['description'] as String?,
        categoryCode: j['categoryCode'] as String?,
        priceFrom: j['priceType'] == 'from',
        price: (j['priceFromTenge'] as num).toInt(),
        minutes: (j['durationMinutes'] as num).toInt(),
        imageUrl: j['imageUrl'] as String?,
      );
}

class SalonMaster {
  const SalonMaster(this.id, this.name, this.photoUrl);
  final String id;
  final String name;
  final String? photoUrl;

  static SalonMaster fromJson(Map<String, dynamic> j) =>
      SalonMaster(j['id'] as String, j['name'] as String, j['photoUrl'] as String?);
}

class SalonDetail {
  const SalonDetail(this.salon, this.hours, this.gallery, this.services, this.masters);
  final SalonCard salon;
  final List<WorkingDay> hours;
  final List<String> gallery;
  final List<SalonOffer> services;
  final List<SalonMaster> masters;

  static SalonDetail fromJson(Map<String, dynamic> j) => SalonDetail(
        SalonCard.fromJson(j['salon'] as Map<String, dynamic>),
        [for (final h in j['workingHours'] as List) WorkingDay.fromJson(h as Map<String, dynamic>)],
        [for (final g in j['gallery'] as List) g as String],
        [for (final s in j['services'] as List) SalonOffer.fromJson(s as Map<String, dynamic>)],
        [for (final m in j['specialists'] as List) SalonMaster.fromJson(m as Map<String, dynamic>)],
      );
}

class PublicReview {
  const PublicReview(this.rating, this.comment, this.serviceTitle, this.specialistName, this.createdOn);
  final int rating;
  final String? comment;
  final String serviceTitle;
  final String? specialistName;
  final DateTime createdOn;

  static PublicReview fromJson(Map<String, dynamic> j) => PublicReview((j['rating'] as num).toInt(), j['comment'] as String?,
      j['serviceTitle'] as String, j['specialistName'] as String?, DateTime.parse(j['createdOn'] as String));
}

class PublicReviewPage {
  const PublicReviewPage(this.average, this.total, this.items, this.hasNext);
  final double? average;
  final int total;
  final List<PublicReview> items;
  final bool hasNext;
}

/// A start time of the grid. [wire] is sent back to the server unchanged.
class BeautySlot {
  const BeautySlot(this.wire, this.start, this.available);
  final String wire;

  /// City wall clock.
  final DateTime start;
  final bool available;

  static BeautySlot fromJson(Map<String, dynamic> j) =>
      BeautySlot(j['start'] as String, CityTime.parse(j['start'] as String), j['available'] == true);
}

/// The client's own appointment: the shared [Appointment] plus where it takes place.
class ClientAppointment {
  const ClientAppointment({
    required this.visit,
    required this.partnerId,
    required this.partnerName,
    this.address,
    this.latitude,
    this.longitude,
    this.completionConfirmed = false,
  });

  final Appointment visit;
  final String partnerId;
  final String partnerName;
  final String? address;
  final double? latitude;
  final double? longitude;
  final bool completionConfirmed;

  static ClientAppointment fromJson(Map<String, dynamic> j) => ClientAppointment(
        visit: Appointment.fromJson(j),
        partnerId: j['partnerId'] as String,
        partnerName: j['partnerName'] as String,
        address: j['addressText'] as String?,
        latitude: _num(j['latitude']),
        longitude: _num(j['longitude']),
        completionConfirmed: j['completionConfirmedAt'] != null,
      );
}

/// What a promo code does to a visit. [indicative]: the price is "from", so the code cannot be applied.
class PromoQuote {
  const PromoQuote(this.code, this.amount, this.discount, this.payable, {this.indicative = false});
  final String code;
  final int amount;
  final int discount;
  final int payable;
  final bool indicative;

  static PromoQuote fromJson(Map<String, dynamic> j) => PromoQuote(
      j['code'] as String, j['orderAmountTenge'] as int, j['discountTenge'] as int, j['payableTenge'] as int,
      indicative: j['indicative'] == true);
}

/// Outcome of a specialist invite code: the salon that now knows this account.
class InviteResult {
  const InviteResult(this.salonName, this.specialistName, this.proRole);
  final String salonName;
  final String specialistName;

  /// `granted`, `pending` or `not_requested`.
  final String proRole;

  static InviteResult fromJson(Map<String, dynamic> j) =>
      InviteResult(j['partnerName'] as String, j['name'] as String, j['proRole'] as String);
}

/// What the server still lets the client do with one booking; [until] is the last moment for a confirmed visit.
class CancellationPolicy {
  const CancellationPolicy({required this.cancellable, required this.reschedulable, this.until});
  final bool cancellable;
  final bool reschedulable;
  final DateTime? until;
}

class ClientBeautyApi {
  const ClientBeautyApi(this.transport);

  final BeautyTransport transport;

  Future<List<BeautyCategory>> categories(String lang) =>
      transport.list('/public/categories', BeautyCategory.fromJson, query: {'lang': lang});

  Future<SalonPage> salons({
    String? city,
    String? categoryId,
    String? query,
    String? sort,
    double? latitude,
    double? longitude,
    bool availableToday = false,
    int page = 0,
  }) async {
    final j = await transport.object('GET', '/public/salons', query: {
      'city': city,
      'categoryId': categoryId,
      'query': query == null || query.isEmpty ? null : query,
      'sort': sort,
      'lat': latitude,
      'lon': longitude,
      'availableToday': availableToday ? true : null,
      'page': page,
    });
    return SalonPage((j['total'] as num).toInt(), [for (final s in j['items'] as List) SalonCard.fromJson(s as Map<String, dynamic>)],
        j['hasNext'] == true);
  }

  Future<SalonDetail> salon(String id, String lang) async =>
      SalonDetail.fromJson(await transport.object('GET', '/public/salons/$id', query: {'lang': lang}));

  Future<PublicReviewPage> reviews(String salonId, String lang, {int page = 0}) async {
    final j = await transport.object('GET', '/public/salons/$salonId/reviews', query: {'lang': lang, 'page': page});
    return PublicReviewPage(_num(j['ratingAverage']), (j['total'] as num).toInt(),
        [for (final r in j['items'] as List) PublicReview.fromJson(r as Map<String, dynamic>)], j['hasNext'] == true);
  }

  /// Times of [date] for a visit of [serviceIds] (first one names the path); needs a signed-in account.
  /// Whether the server has the direction switched on. A server without the endpoint has it on.
  Future<bool> enabled() async {
    try {
      return (await transport.object('GET', '/public/status'))['enabled'] != false;
    } on BeautyException catch (e) {
      if (e.code == 'http_404' || e.code == 'not_found') return true;
      rethrow;
    }
  }

  static String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Public: guests see real free times too.
  Future<List<BeautySlot>> slots(String salonId, List<String> serviceIds, DateTime date, {String? specialistId}) =>
      transport.list('/public/salons/$salonId/slots', BeautySlot.fromJson, query: {
        'date': _day(date),
        'serviceIds': serviceIds,
        'specialistId': ?specialistId,
      });

  /// The earliest free start in the booking window, or null when there is none.
  Future<String?> nextSlot(String salonId, List<String> serviceIds, {String? specialistId}) async =>
      (await transport.object('GET', '/public/salons/$salonId/next-slot', query: {'serviceIds': serviceIds, 'specialistId': ?specialistId}))['start'] as String?;

  /// Ids of the masters who can take all of [serviceIds].
  Future<Set<String>> bookableMasters(String salonId, List<String> serviceIds) async =>
      {...await transport.list('/public/salons/$salonId/specialists', (j) => j['id'] as String, query: {'serviceIds': serviceIds})};

  Future<CancellationPolicy> cancellationPolicy(String id) async {
    final j = await transport.object('GET', '/consumer/appointments/$id/cancellation-policy');
    final until = j['until'] as String?;
    return CancellationPolicy(
        cancellable: j['cancellable'] as bool, reschedulable: j['reschedulable'] as bool, until: until == null ? null : CityTime.parse(until));
  }

  /// Free times for moving one booking; its own current time does not block them.
  Future<List<BeautySlot>> rescheduleSlots(String id, DateTime date) =>
      transport.list('/consumer/appointments/$id/reschedule-slots', BeautySlot.fromJson, query: {'date': _day(date)});

  /// Salons stop seeing the client's name and phone on the bookings made so far.
  Future<void> eraseContact() => transport.call('DELETE', '/consumer/client-contact');

  Future<ClientAppointment> book(String key,
      {required List<String> serviceIds, String? specialistId, required String slotStart}) async {
    final j = await transport.object('POST', '/consumer/appointments',
        headers: {'Idempotency-Key': key},
        body: {'serviceIds': serviceIds, 'specialistId': ?specialistId, 'slotStart': slotStart});
    return ClientAppointment.fromJson(j);
  }

  static const appointmentPageSize = 50;

  /// Page 0 holds the newest visits; later pages are older.
  Future<({List<ClientAppointment> items, bool hasNext})> appointments(String lang, {int page = 0}) => transport.page(
      '/consumer/appointments', ClientAppointment.fromJson, query: {'lang': lang, 'page': page, 'size': appointmentPageSize});

  Future<ClientAppointment> appointment(String id, String lang) async =>
      ClientAppointment.fromJson(await transport.object('GET', '/consumer/appointments/$id', query: {'lang': lang}));

  Future<void> cancel(String id, {String? reason, int? expectedVersion}) => transport.call(
      'POST', '/consumer/appointments/$id/cancel',
      query: {'expectedVersion': expectedVersion}, body: {'reason': ?reason});

  Future<void> reschedule(String id, String slotStart, {int? expectedVersion}) => transport.call(
      'POST', '/consumer/appointments/$id/reschedule',
      query: {'expectedVersion': expectedVersion}, body: {'slotStart': slotStart});

  Future<void> confirmCompletion(String id) => transport.call('POST', '/consumer/appointments/$id/confirm-completion');

  Future<SalonReview> review(String id) async => SalonReview.fromJson(await transport.object('GET', '/consumer/appointments/$id/review'));

  Future<void> submitReview(String id,
          {required int rating, bool? punctual, bool? quality, bool? tidy, String? comment}) =>
      transport.call('POST', '/consumer/appointments/$id/review', body: {
        'rating': rating,
        'punctual': ?punctual,
        'quality': ?quality,
        'tidy': ?tidy,
        'comment': ?comment,
      });

  /// Whether promo codes are switched on; a server without them answers no.
  Future<bool> promoEnabled() async {
    try {
      return (await transport.object('GET', '/consumer/promo-availability'))['enabled'] == true;
    } on BeautyException {
      return false;
    }
  }

  /// What [code] would take off a new visit of [serviceIds]; changes nothing.
  Future<PromoQuote> quotePromo(String code, List<String> serviceIds) async => PromoQuote.fromJson(
      await transport.object('POST', '/consumer/promo-quote', body: {'code': code, 'serviceIds': serviceIds}));

  Future<PromoQuote> applyPromo(String appointmentId, String code) async => PromoQuote.fromJson(
      await transport.object('PUT', '/consumer/appointments/$appointmentId/promo', body: {'code': code}));

  Future<void> removePromo(String appointmentId) => transport.call('DELETE', '/consumer/appointments/$appointmentId/promo');

  Future<Payment> payment(String id) async => Payment.fromJson(await transport.object('GET', '/consumer/appointments/$id/payment'));

  Future<Payment> choosePayment(String id, String method) async => Payment.fromJson(
      await transport.object('PUT', '/consumer/appointments/$id/payment', body: {'method': method}));

  Future<Payment> claimPayment(String id) async =>
      Payment.fromJson(await transport.object('POST', '/consumer/appointments/$id/payment/claim'));

  /// Accepts or declines the salon's final amount. [amountTenge] is the amount the client saw: a changed one is
  /// refused with `price_changed`.
  Future<Payment> answerFinalPrice(String id, int amountTenge, {required bool accept}) async =>
      Payment.fromJson(await transport.object(
          'POST', '/consumer/appointments/$id/final-price/${accept ? 'accept' : 'decline'}',
          body: {'amountTenge': amountTenge}));

  Future<List<SalonCard>> favorites() => transport.list('/consumer/favorites/salons', SalonCard.fromJson);

  Future<void> setFavorite(String salonId, bool favorite) =>
      transport.call(favorite ? 'PUT' : 'DELETE', '/consumer/favorites/salons/$salonId');

  Future<BeautyFeed> notifications() async => BeautyFeed.fromJson(await transport.object('GET', '/me/notifications'));

  Future<void> markNotificationsRead() => transport.call('POST', '/me/notifications/read');

  Future<InviteResult> acceptInvite(String code) async =>
      InviteResult.fromJson(await transport.object('POST', '/pro/invite/accept', body: {'code': code}));
}
