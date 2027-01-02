import '../orders/models.dart';
import '../orders/orders_api.dart';

typedef ReviewRow = ({Order order, OrderReview review});

/// The company's reviews, newest first. The partner contract has no aggregate: the completed orders are read
/// and then each order's review. [unread] counts the orders whose review could not be read.
Future<({List<ReviewRow> rows, int unread})> readCompanyReviews(OrdersApi api) async {
  final orders = await api.list();
  var unread = 0;
  final fetched = await Future.wait(orders.where((o) => o.status == OrderStatus.completed).map((order) async {
    try {
      final review = (await api.feedback(order.id)).review;
      return review == null ? null : (order: order, review: review);
    } catch (_) {
      unread++; // one unreadable order must not hide the others
      return null;
    }
  }));
  final rows = [for (final row in fetched) ?row]..sort((a, b) => b.review.createdAt.compareTo(a.review.createdAt));
  return (rows: rows, unread: unread);
}

/// «4,8» over [rows], which must not be empty.
String averageRating(String lang, List<ReviewRow> rows) {
  final average = (rows.fold<int>(0, (sum, row) => sum + row.review.rating) / rows.length).toStringAsFixed(1);
  return lang == 'en' ? average : average.replaceAll('.', ',');
}
