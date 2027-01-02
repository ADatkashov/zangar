import '../checkout/checkout_api.dart';
import '../disputes/threads_api.dart';
import '../home/home_api.dart';
import '../home/home_models.dart';
import '../service_details/details_api.dart';
import '../service_details/details_models.dart';
import '../orders/orders_api.dart';
import '../orders/orders_models.dart';
import 'models.dart';

/// Service catalog and slot availability (read-only for the consumer).
abstract interface class ServiceCatalog {
  Future<List<ServiceOffer>> listServices();

  /// Active categories for the filter chips.
  Future<List<OfferCategory>> listCategories();
  Future<List<TimeSlot>> slots(String serviceId, DateTime day);
}

/// Booking requests. Confirmation is done by the partner (ZANGAR Business); the consumer app only reads the status.
abstract interface class BookingApi {
  Future<BookingRequest> submit(BookingDraft draft);
  Future<BookingRequest> refresh(String id);
  Future<List<BookingRequest>> mine();
  Future<List<PriceProposal>> prices(String id);
  Future<PriceProposal> decidePrice(String id, String priceId, {required bool approve, int? revision});

  /// The customer's review of a completed order, or null while there is none.
  Future<OrderReview?> review(String id);
  Future<OrderReview> submitReview(String id, {required int rating, String? comment});
  Future<List<Dispute>> disputes(String id);
  Future<Dispute> openDispute(String id, {required DisputeReason reason, required String description});

  /// Whether the customer already confirmed that the completed order was done (the server is the only source of truth).
  Future<bool> completionConfirmed(String id);

  /// Confirms the completed order. Idempotent. The server refuses with 409 `dispute_open` while a report is open.
  Future<void> confirmCompletion(String id);

  /// Photos of the customer's own order that the server confirmed (metadata only).
  Future<List<BookingPhoto>> photos(String id);

  /// A fresh short-lived read URL of one photo. A credential: ask on every view, never store or log it.
  Future<String> photoViewUrl(String id, String photoId);
}

/// Wired into the real app until the backend contract exists: every call reports the missing contract honestly
/// (the UI shows the "service not connected" state), and no sample data is invented.
class NotConnectedBackend implements ServiceCatalog, BookingApi, HomeApi, ServiceDetailsApi, CheckoutApi, OrdersApi, ThreadsApi {
  const NotConnectedBackend();
  static const _e = ContractUnavailable('no booking API in this environment');

  @override
  Future<HomeData> home(String lang) async => throw _e;
  @override
  Future<void> setFavorite(String serviceId, bool favorite) async => throw _e;
  @override
  Future<ServiceOffer> service(String id) async => throw _e;
  @override
  Future<ServiceDetails> details(String id, {String? city, required String lang}) async => throw _e;
  @override
  Future<List<ServiceOffer>> listServices() async => throw _e;
  @override
  Future<List<OfferCategory>> listCategories() async => throw _e;
  @override
  Future<List<TimeSlot>> slots(String serviceId, DateTime day) async => throw _e;
  @override
  Future<BookingRequest> submit(BookingDraft draft) async => throw _e;
  @override
  Future<BookingRequest> refresh(String id) async => throw _e;
  @override
  Future<List<BookingRequest>> mine() async => throw _e;
  @override
  Future<List<PriceProposal>> prices(String id) async => throw _e;
  @override
  Future<PriceProposal> decidePrice(String id, String priceId, {required bool approve, int? revision}) async => throw _e;
  @override
  Future<OrderReview?> review(String id) async => throw _e;
  @override
  Future<OrderReview> submitReview(String id, {required int rating, String? comment}) async => throw _e;
  @override
  Future<List<Dispute>> disputes(String id) async => throw _e;
  @override
  Future<Dispute> openDispute(String id, {required DisputeReason reason, required String description}) async => throw _e;
  @override
  Future<bool> completionConfirmed(String id) async => throw _e;
  @override
  Future<void> confirmCompletion(String id) async => throw _e;
  @override
  Future<List<BookingPhoto>> photos(String id) async => throw _e;
  @override
  Future<String> photoViewUrl(String id, String photoId) async => throw _e;
  @override
  Future<PhotoTicket> reservePhoto(String contentType, int sizeBytes) async => throw _e;
  @override
  Future<void> confirmPhoto(String id) async => throw _e;
  @override
  Future<void> deletePhoto(String id) async => throw _e;
  @override
  Future<String> photoUrl(String id) async => throw _e;
  @override
  Future<GeoCity> cityBounds(String city) async => throw _e;
  @override
  Future<List<GeoPlace>> searchAddress(String query, {required String city, required String lang}) async => throw _e;
  @override
  Future<GeoPlace?> reverse(double latitude, double longitude, {required String city, required String lang}) async => throw _e;
  @override
  Future<Map<String, Object?>?> loadDraft(String serviceId) async => throw _e;
  @override
  Future<void> saveDraft(String serviceId, Map<String, Object?> draft) async => throw _e;
  @override
  Future<void> deleteDraft(String serviceId) async => throw _e;
  @override
  Future<OrdersPage> orders({required OrdersTab tab, String? q, String? cursor, int limit = 20, required String lang}) async => throw _e;
  @override
  Future<OrderDetailData> orderDetail(String id, {required String lang}) async => throw _e;
  @override
  Future<List<OrderDocument>> orderDocuments(String id) async => throw _e;
  @override
  Future<EstimateDocumentData> estimateDocument(String id, {required String lang}) async => throw _e;
  @override
  Future<void> cancelOrder(String id, {String? reason, String? category}) async => throw _e;
  @override
  Future<void> rescheduleOrder(String id, DateTime slot) async => throw _e;
  @override
  Future<void> confirmOrderCompletion(String id) async => throw _e;
  @override
  Future<String> workPhotoUrl(String orderId, String photoId) async => throw _e;
  @override
  Future<OrderReviewData> submitOrderReview(String id, {required int rating, String? comment, required bool punctual, required bool quality, required bool tidy, List<String> photoIds = const []}) async => throw _e;
  @override
  Future<PhotoTicket> reserveReviewPhoto(String contentType, int sizeBytes) async => throw _e;
  @override
  Future<void> confirmReviewPhoto(String id) async => throw _e;
  @override
  Future<void> deleteReviewPhoto(String id) async => throw _e;
  @override
  Future<String> reviewPhotoUrl(String orderId, String photoId) async => throw _e;
  @override
  Future<List<ThreadMessage>> threadMessages(ThreadRef ref) async => throw _e;
  @override
  Future<ThreadMessage> postThreadMessage(ThreadRef ref, {required String id, required String body, List<String> photoIds = const []}) async => throw _e;
  @override
  Future<String> cancelDispute(String bookingId, String disputeId) async => throw _e;
  @override
  Future<PhotoTicket> reserveThreadPhoto(ThreadRef ref, String contentType, int sizeBytes) async => throw _e;
  @override
  Future<void> confirmThreadPhoto(ThreadRef ref, String photoId) async => throw _e;
  @override
  Future<String> threadPhotoUrl(ThreadRef ref, String photoId) async => throw _e;
}
