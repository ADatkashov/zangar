/// Client-side view of the Home Services booking contract.
///
/// There is NO booking API in this repository yet (ADR-008 is only proposed). These types describe what the screens need so the
/// real contract can be mapped onto them; see `docs/booking-contract-gap.md`. Nothing here is persisted by the app.
/// Mirrors the server state machine (api/openapi.yaml `Status`). The client never sets a status; it only shows what the server said.
enum BookingStatus {
  pending, confirmed, declined, cancelled, assigned, accepted, enRoute, arrived, inProgress, completed;

  bool get isActive => switch (this) {
    pending || confirmed || assigned || accepted || enRoute || arrived || inProgress => true,
    completed || cancelled || declined => false,
  };
}

class ServiceOffer {
  const ServiceOffer({
    required this.id,
    required this.title,
    required this.summary,
    required this.priceFromTenge,
    required this.masterName,
    this.photoUrl,
    this.rating,
    this.reviews,
    this.included = const [],
    this.hours,
    this.categoryId,
    this.priceType = 'from',
    this.slotMinutes = 60,
    this.city,
  });

  final String id;
  final String title;
  final String summary;
  final int priceFromTenge;
  /// How the price is meant: `fixed`, `from`, `negotiable` or `after_diagnostics` (the server's wire values).
  final String priceType;
  final String masterName;
  final String? photoUrl;
  final double? rating;
  final int? reviews;
  final List<String> included;
  final String? hours;
  final String? categoryId;

  /// Length of one bookable interval (from the server), used to show "18:00 – 20:00".
  final int slotMinutes;

  /// The city of the service (its wire slug); the address must be inside it.
  final String? city;

  ServiceOffer withPriceType(String type) => ServiceOffer(
        id: id,
        title: title,
        summary: summary,
        priceFromTenge: priceFromTenge,
        masterName: masterName,
        photoUrl: photoUrl,
        rating: rating,
        reviews: reviews,
        included: included,
        hours: hours,
        categoryId: categoryId,
        priceType: type,
        slotMinutes: slotMinutes,
        city: city,
      );
}

/// A catalog category as the server returns it; the title is picked by language.
class OfferCategory {
  const OfferCategory({required this.id, required this.titleRu, required this.titleKk, required this.titleEn});
  final String id;
  final String titleRu;
  final String titleKk;
  final String titleEn;
  String title(String lang) => switch (lang) { 'kk' => titleKk, 'en' => titleEn, _ => titleRu };
}

/// A bookable slot as reported by the server. `available == false` is rendered as "Занято", never hidden.
class TimeSlot {
  const TimeSlot(this.start, {this.available = true});
  final DateTime start;
  final bool available;
}

class BookingDraft {
  const BookingDraft({
    required this.service,
    required this.slot,
    required this.street,
    this.apartment = '',
    this.comment = '',
    this.urgent = false,
    this.materialsNeeded = false,
    this.latitude,
    this.longitude,
    this.entrance = '',
    this.floor = '',
    this.addressComment = '',
    this.photoIds = const [],
    this.checkoutId,
  });

  final ServiceOffer service;
  final DateTime slot;
  final String street;
  final String apartment;

  /// The description of the problem (the order's note).
  final String comment;
  final bool urgent;
  final bool materialsNeeded;
  final double? latitude;
  final double? longitude;
  final String entrance;
  final String floor;
  final String addressComment;

  /// Uploaded problem photos (server ids).
  final List<String> photoIds;

  /// Identifies one checkout attempt; part of the Idempotency-Key so a retry replays instead of duplicating, while a later,
  /// identical order is a new one.
  final String? checkoutId;
}

class BookingRequest {
  const BookingRequest({required this.id, required this.draft, required this.status, this.orderNumber, this.priceType, this.priceFromTenge, this.photoCount = 0, this.imageUrl});
  final String id;
  final BookingDraft draft;

  /// "Z-100001", assigned by the server.
  final String? orderNumber;

  /// The server's snapshot of the price at creation (`fixed`, `from`, `negotiable`, `after_diagnostics`); null on old orders.
  final String? priceType;
  final int? priceFromTenge;
  final int photoCount;

  /// Short-lived read URL of the service cover, when the server has one.
  final String? imageUrl;

  /// Set only from the server's answer. The client never moves a request to `confirmed` by itself.
  final BookingStatus status;
}

/// Thrown when the backend contract does not exist yet or cannot be reached.
class ContractUnavailable implements Exception {
  const ContractUnavailable(this.reason);
  final String reason;
  @override
  String toString() => 'ContractUnavailable($reason)';
}

/// The slot was taken between the list and the submit (HTTP 409 in the future contract).
class SlotTaken implements Exception {
  const SlotTaken();
}

enum PriceKind { estimate, extra }

enum PriceStatus { proposed, approved, rejected, withdrawn }

/// A price the master proposed on site. The customer decides; nothing is applied locally before the server answers.
class PriceProposal {
  const PriceProposal({required this.id, required this.kind, required this.title, required this.amountTenge, this.note, required this.status, this.revision, this.items = const []});
  final String id;
  final PriceKind kind;
  final String title;
  final int amountTenge;
  final String? note;
  final PriceStatus status;

  /// Grows every time the master changes a price; the decision names the one the customer saw.
  final int? revision;

  /// The priced positions the master entered; empty when the estimate is a single amount.
  final List<PriceItem> items;
}

class PriceItem {
  const PriceItem({required this.title, required this.qty, required this.unit, required this.totalTenge});
  final String title;
  final int qty;
  final String unit;
  final int totalTenge;
}

/// Query of a price decision: the revision the customer saw, when known.
Map<String, String>? revisionQuery(int? revision) => revision == null ? null : {'revision': '$revision'};

/// The customer's single review of a completed order (the server allows one per order).
class OrderReview {
  const OrderReview({required this.rating, this.comment});
  final int rating;
  final String? comment;
}

enum DisputeReason { price, quality, noShow, damage, other }

enum DisputeStatus { open, resolved, rejected, cancelled }

/// A complaint about an order in progress or completed. The status and resolution are whatever Control decided; the app never sets them.
class Dispute {
  const Dispute({required this.id, required this.reason, required this.description, required this.status, this.resolution, this.openedBy});
  final String id;
  final DisputeReason reason;
  final String description;
  final DisputeStatus status;
  final String? resolution;

  /// `consumer` or `business`; null when the server does not say.
  final String? openedBy;

  /// A company's report is not the customer's to withdraw (the server answers 409).
  bool get byBusiness => openedBy == 'business';
}

/// An uploaded photo of the order. The bytes stay in private storage; they are read through a short-lived URL.
class BookingPhoto {
  const BookingPhoto({required this.id, required this.kind, required this.sizeBytes});
  final String id;
  final String kind; // before | after | evidence
  final int sizeBytes;
}
