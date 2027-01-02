import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

/// `pending` has no moderator decision yet; `hidden` was decided and is not published.
enum ReviewState { pending, hidden, published }

/// One customer review in the Control moderation queue (slot 076-080).
/// No consumer identity is exposed by the server contract; [specialistName] is the master of the order.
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
    this.state,
    this.specialistName,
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

  /// Null from a server that does not tell pending from hidden.
  final ReviewState? state;

  /// Null from an older server and for an order without a specialist.
  final String? specialistName;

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
    specialistName: specialistName,
    state: switch ((state, published)) {
      (null, _) || (_, null) => state,
      (_, true) => ReviewState.published,
      (_, false) => ReviewState.hidden,
    },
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
    this.history = const [],
    this.photos = const [],
  });
  final List<({String id, int sizeBytes})> photos;
  final List<({bool published, DateTime at})> history;
  final ControlReview review;
  final String orderStatus;
  final DateTime slot;
  final String street;
  final String apartment;

  String get address => apartment.isEmpty || apartment == '-' ? street : '$street, $apartment';
}

typedef ReviewSummary = ({int total, double? average, int positive, int neutral, int negative});

abstract class ReviewsApi {
  Future<ReviewSummary> summary();

  /// Newest first; [published] null returns every review (server caps the list).
  /// A server without [state] ignores it, so pass the matching [published] too and check the rows' `state`.
  /// [from]/[to] bound the review creation time; [offerId] and [specialistId] narrow to one service or specialist, [partnerId] to one company.
  Future<List<ControlReview>> list({
    bool? published,
    ReviewState? state,
    String q = '',
    int? rating,
    DateTime? from,
    DateTime? to,
    String? offerId,
    String? specialistId,
    String? partnerId,
    int limit = 200,
    int offset = 0,
  });

  /// Allow or revoke inclusion in public catalog aggregates (existing endpoint). [reason] (up to 300 characters) is kept in the
  /// moderation history.
  Future<void> setPublished(String reviewId, bool published, {String? reason});

  /// One review with order context (slot 078).
  Future<ControlReviewDetail> review(String id);
  Future<String> photoViewUrl(String reviewId, String photoId);
}

class HttpReviewsApi implements ReviewsApi {
  HttpReviewsApi({required this.baseUrl, required this.send, this.timeout = ControlTimeouts.coldStart});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  @override
  Future<List<ControlReview>> list({
    bool? published,
    ReviewState? state,
    String q = '',
    int? rating,
    DateTime? from,
    DateTime? to,
    String? offerId,
    String? specialistId,
    String? partnerId,
    int limit = 200,
    int offset = 0,
  }) async {
    final url = Uri.parse('$baseUrl/api/v1/control/reviews').replace(
      queryParameters: {
        if (published != null) 'published': '$published',
        'state': ?state?.name,
        if (q.isNotEmpty) 'q': q,
        if (rating != null) 'rating': '$rating',
        if (from != null) 'from': from.toUtc().toIso8601String(),
        if (to != null) 'to': to.toUtc().toIso8601String(),
        'offerId': ?offerId,
        'specialistId': ?specialistId,
        'partnerId': ?partnerId,
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    final body = await controlJson(send, timeout, () => http.Request('GET', url)..headers['Accept'] = 'application/json');
    return [for (final j in body as List<dynamic>) _review(j as Map<String, dynamic>)];
  }

  @override
  Future<ReviewSummary> summary() async {
    final j = await controlJson(
      send,
      timeout,
      () => http.Request('GET', Uri.parse('$baseUrl/api/v1/control/reviews/summary'))..headers['Accept'] = 'application/json',
    ) as Map<String, dynamic>;
    return (
      total: j['total'] as int,
      average: (j['average'] as num?)?.toDouble(),
      positive: j['positive'] as int,
      neutral: j['neutral'] as int,
      negative: j['negative'] as int,
    );
  }

  @override
  Future<ControlReviewDetail> review(String id) async {
    final j = await controlJson(
      send,
      timeout,
      () => http.Request('GET', Uri.parse('$baseUrl/api/v1/control/reviews/$id'))..headers['Accept'] = 'application/json',
    ) as Map<String, dynamic>;
    return ControlReviewDetail(
      review: _review(j),
      photos: [
        for (final photo in (j['photos'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>())
          (id: photo['id'] as String, sizeBytes: photo['sizeBytes'] as int),
      ],
      history: [
        for (final event in (j['moderationHistory'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>())
          (published: event['published'] as bool, at: HttpDisputesApi.wall(event['createdAt'] as String)),
      ],
      orderStatus: j['orderStatus'] as String,
      slot: HttpDisputesApi.wall(j['slot'] as String),
      street: (j['street'] as String?) ?? '',
      apartment: (j['apartment'] as String?) ?? '',
    );
  }

  @override
  Future<String> photoViewUrl(String reviewId, String photoId) async {
    final path = Uri.parse('$baseUrl/api/v1/control/reviews/$reviewId/photos/$photoId/view');
    final json = await controlJson(send, timeout, () => http.Request('GET', path)..headers['Accept'] = 'application/json') as Map<String, dynamic>;
    return json['url'] as String;
  }

  @override
  Future<void> setPublished(String reviewId, bool published, {String? reason}) async {
    await controlJson(
      send,
      timeout,
      () => http.Request('PUT', Uri.parse('$baseUrl/api/v1/control/reviews/$reviewId/publication'))
        ..headers['Accept'] = 'application/json'
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode({'published': published, if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim()}),
    );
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
    state: ReviewState.values.asNameMap()[j['state']],
    specialistName: j['specialistName'] as String?,
  );
}
