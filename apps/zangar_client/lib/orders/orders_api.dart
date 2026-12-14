import '../checkout/checkout_api.dart' show PhotoTicket;
import 'orders_models.dart';

/// Server side of "Мои заказы", the order history and the review (Home Services `/api/v1/me/orders`, `/me/review-photos`).
/// Implemented by the HTTP backend; failures are `BookingApiException`s.
abstract interface class OrdersApi {
  /// One page of the customer's orders in [tab]; [q] searches the order number and the service title on the server.
  Future<OrdersPage> orders({required OrdersTab tab, String? q, String? cursor, int limit = 20, required String lang});

  Future<OrderDetailData> orderDetail(String id, {required String lang});

  Future<List<OrderDocument>> orderDocuments(String id);

  /// 404 `document_not_issued` when the master has proposed no estimate.
  Future<EstimateDocumentData> estimateDocument(String id, {required String lang});

  /// Cancels with an optional reason; a repeat answers 409 `invalid_state`.
  Future<void> cancelOrder(String id, {String? reason, String? category});

  /// Moves the order to another slot (the same free slots the checkout offers).
  Future<void> rescheduleOrder(String id, DateTime slot);

  Future<void> confirmOrderCompletion(String id);

  /// A short-lived read URL of the master's work photo.
  Future<String> workPhotoUrl(String orderId, String photoId);

  Future<OrderReviewData> submitOrderReview(
    String id, {
    required int rating,
    String? comment,
    required bool punctual,
    required bool quality,
    required bool tidy,
    List<String> photoIds = const [],
  });

  Future<PhotoTicket> reserveReviewPhoto(String contentType, int sizeBytes);
  Future<void> confirmReviewPhoto(String id);
  Future<void> deleteReviewPhoto(String id);

  /// The read URL of a review photo that belongs to the published review of an order.
  Future<String> reviewPhotoUrl(String orderId, String photoId);
}
