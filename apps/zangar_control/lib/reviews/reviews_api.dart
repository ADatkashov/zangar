import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';

/// One customer review in the Control moderation queue (slot 076-080).
/// No consumer identity is exposed by the server contract.
class ControlReview {
  const ControlReview({
    required this.id,
    required this.bookingId,
    required this.orderNumber,
    required this.serviceTitle,
    required this.partnerName,
    required this.rating,
    required this.comment,
    required this.punctual,
    required this.quality,
    required this.tidy,
    required this.published,
    required this.createdAt,
  });

  final String id;
  final String bookingId;
  final String orderNumber;
  final String serviceTitle;
  final String partnerName;
  final int rating;
  final String? comment;
  final bool punctual;
  final bool quality;
  final bool tidy;
  final bool published;
  final String createdAt;

  ControlReview copyWith({bool? published}) => ControlReview(
        id: id,
        bookingId: bookingId,
        orderNumber: orderNumber,
        serviceTitle: serviceTitle,
        partnerName: partnerName,
        rating: rating,
        comment: comment,
        punctual: punctual,
        quality: quality,
        tidy: tidy,
        published: published ?? this.published,
        createdAt: createdAt,
      );
}

/// A review with its order context (slot 078 detail read).
class ControlReviewDetail {
  const ControlReviewDetail({
    required this.review,
    required this.orderStatus,
    required this.slot,
    this.street = '',
    this.apartment = '',
  });
  final ControlReview review;
  final String orderStatus;
  final DateTime slot;
  final String street;
  final String apartment;

  String get address => apartment.isEmpty || apartment == '-' ? street : '$street, $apartment';
}

abstract class ReviewsApi {
  /// Newest first; [published] null returns every review (server caps the list).
  Future<List<ControlReview>> list({bool? published});

  /// Allow or revoke inclusion in public catalog aggregates (existing endpoint).
  Future<void> setPublished(String reviewId, bool published);

  /// One review with order context (slot 078).
  Future<ControlReviewDetail> review(String id);
}

class HttpReviewsApi implements ReviewsApi {
  HttpReviewsApi({required this.baseUrl, required this.send, this.timeout = const Duration(seconds: 100)});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  @override
  Future<List<ControlReview>> list({bool? published}) async {
    final query = published == null ? '' : '?published=$published';
    final body = await controlJson(send, timeout, () => http.Request('GET', Uri.parse('$baseUrl/api/v1/control/reviews$query'))
      ..headers['Accept'] = 'application/json');
    return [for (final j in body as List<dynamic>) _review(j as Map<String, dynamic>)];
  }

  @override
  Future<ControlReviewDetail> review(String id) async {
    final j = await controlJson(send, timeout, () => http.Request('GET', Uri.parse('$baseUrl/api/v1/control/reviews/$id'))
      ..headers['Accept'] = 'application/json') as Map<String, dynamic>;
    return ControlReviewDetail(
      review: _review(j),
      orderStatus: j['orderStatus'] as String,
      slot: HttpDisputesApi.wall(j['slot'] as String),
      street: (j['street'] as String?) ?? '',
      apartment: (j['apartment'] as String?) ?? '',
    );
  }

  @override
  Future<void> setPublished(String reviewId, bool published) async {
    await controlJson(send, timeout, () => http.Request('PUT', Uri.parse('$baseUrl/api/v1/control/reviews/$reviewId/publication'))
      ..headers['Accept'] = 'application/json'
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({'published': published}));
  }

  static ControlReview _review(Map<String, dynamic> j) => ControlReview(
        id: j['id'] as String,
        bookingId: j['bookingId'] as String,
        orderNumber: (j['orderNumber'] as String?) ?? '',
        serviceTitle: (j['serviceTitle'] as String?) ?? '',
        partnerName: (j['partnerName'] as String?) ?? '',
        rating: (j['rating'] as num?)?.toInt() ?? 0,
        comment: j['comment'] as String?,
        punctual: (j['punctual'] as bool?) ?? false,
        quality: (j['quality'] as bool?) ?? false,
        tidy: (j['tidy'] as bool?) ?? false,
        published: (j['published'] as bool?) ?? false,
        createdAt: (j['createdAt'] as String?) ?? '',
      );
}
