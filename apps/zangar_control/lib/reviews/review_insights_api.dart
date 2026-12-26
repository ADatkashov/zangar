import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

/// A complaint a business filed about a review (slot 079).
class ReviewComplaint {
  const ReviewComplaint({
    required this.id,
    required this.number,
    required this.reviewId,
    required this.orderNumber,
    required this.rating,
    required this.reviewPublished,
    required this.partnerName,
    required this.reason,
    required this.priority,
    required this.status,
    required this.createdAt,
    this.reviewComment,
    this.comment,
    this.resolution,
    this.decidedAt,
  });

  factory ReviewComplaint.fromJson(Map<String, dynamic> j) => ReviewComplaint(
    id: j['id'] as String,
    number: j['number'] as String,
    reviewId: j['reviewId'] as String,
    orderNumber: j['orderNumber'] as String,
    rating: j['rating'] as int,
    reviewComment: j['reviewComment'] as String?,
    reviewPublished: j['reviewPublished'] as bool,
    partnerName: j['partnerName'] as String,
    reason: j['reason'] as String,
    priority: j['priority'] as String,
    comment: j['comment'] as String?,
    status: j['status'] as String,
    resolution: j['resolution'] as String?,
    createdAt: DateTime.parse(j['createdAt'] as String),
    decidedAt: j['decidedAt'] == null
        ? null
        : DateTime.parse(j['decidedAt'] as String),
  );

  final String id;
  final String number;
  final String reviewId;
  final String orderNumber;
  final int rating;
  final String? reviewComment;
  final bool reviewPublished;
  final String partnerName;
  final String reason;
  final String priority;
  final String? comment;

  /// new | in_work | resolved | rejected
  final String status;
  final String? resolution;
  final DateTime createdAt;
  final DateTime? decidedAt;
}

typedef ComplaintCounts = ({int created, int inWork, int resolved, int rejected});

typedef ComplaintPage = ({
  int total,
  ComplaintCounts counts,
  List<ReviewComplaint> items,
});

/// One message under a review: a Control or Business reply (`GET /control/reviews/{id}/replies`).
class ReviewReply {
  const ReviewReply({required this.id, required this.authorRole, required this.body, required this.createdAt});

  factory ReviewReply.fromJson(Map<String, dynamic> j) => ReviewReply(
    id: j['id'] as String,
    authorRole: j['authorRole'] as String,
    body: j['body'] as String,
    createdAt: DateTime.parse(j['createdAt'] as String),
  );

  final String id;

  /// control | business
  final String authorRole;
  final String body;
  final DateTime createdAt;
}

/// Rating analytics over published reviews (slot 080). [categories] follow the platform categories with at least one review.
typedef RatingAnalytics = ({
  int total,
  double? average,
  double? delta,
  int positive,
  int neutral,
  int negative,
  int withDispute,
  String bucket,
  List<({int stars, int count})> distribution,
  List<({DateTime date, double? average, int reviews})> timeline,
  List<({String id, String name, String? specialty, double? average, int reviews})>
  topSpecialists,
  ({int published, int hidden, int pending}) moderation,
  List<({String? id, String? titleRu, String? titleKk, String? titleEn, double? average, int reviews, double? delta})> categories,
});

abstract interface class ReviewInsightsApi {
  Future<ComplaintPage> complaints({
    String? status,
    String? reason,
    String? priority,
    String query = '',
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  });

  /// decision: in_work | resolved | rejected. Resolve and reject need a resolution; 409 `complaint_decided` afterwards.
  Future<ReviewComplaint> decide(
    String id,
    String decision, {
    String? resolution,
    bool hideReview = false,
  });

  /// [from]/[to] default to the last 30 days on the server; [city] is an offer city slug.
  Future<RatingAnalytics> analytics({
    DateTime? from,
    DateTime? to,
    String? city,
    String? categoryId,
    int minReviews = 20,
    int top = 5,
  });

  /// Reply thread under a review, oldest first (404 `review_not_found`).
  Future<List<ReviewReply>> replies(String reviewId);

  /// Adds a Control reply of up to 1000 characters.
  Future<ReviewReply> reply(String reviewId, String body);
}

class HttpReviewInsightsApi implements ReviewInsightsApi {
  HttpReviewInsightsApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.standard,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Map<String, dynamic>> _call(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) async {
    final out = await controlJson(send, timeout, () {
      final r =
          http.Request(
              method,
              Uri.parse('$baseUrl$path').replace(queryParameters: query),
            )
            ..headers['Accept'] = 'application/json';
      if (body != null) {
        r.headers['Content-Type'] = 'application/json';
        r.body = jsonEncode(body);
      }
      return r;
    });
    return out! as Map<String, dynamic>;
  }

  @override
  Future<ComplaintPage> complaints({
    String? status,
    String? reason,
    String? priority,
    String query = '',
    DateTime? from,
    DateTime? to,
    int limit = 20,
    int offset = 0,
  }) async {
    final j = await _call(
      'GET',
      '/api/v1/control/review-complaints',
      query: {
        'status': ?status,
        'reason': ?reason,
        'priority': ?priority,
        if (query.trim().isNotEmpty) 'q': query.trim(),
        if (from != null) 'from': from.toUtc().toIso8601String(),
        if (to != null) 'to': to.toUtc().toIso8601String(),
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    final c = j['counts'] as Map<String, dynamic>;
    return (
      total: j['total'] as int,
      counts: (
        created: c['created'] as int,
        inWork: c['inWork'] as int,
        resolved: c['resolved'] as int,
        rejected: c['rejected'] as int,
      ),
      items: [
        for (final r in (j['items'] as List<dynamic>).cast<Map<String, dynamic>>())
          ReviewComplaint.fromJson(r),
      ],
    );
  }

  @override
  Future<ReviewComplaint> decide(
    String id,
    String decision, {
    String? resolution,
    bool hideReview = false,
  }) async => ReviewComplaint.fromJson(
    await _call(
      'POST',
      '/api/v1/control/review-complaints/$id/decision',
      body: {
        'decision': decision,
        if (resolution != null && resolution.trim().isNotEmpty)
          'resolution': resolution.trim(),
        if (hideReview) 'hideReview': true,
      },
    ),
  );

  @override
  Future<RatingAnalytics> analytics({
    DateTime? from,
    DateTime? to,
    String? city,
    String? categoryId,
    int minReviews = 20,
    int top = 5,
  }) async {
    final j = await _call(
      'GET',
      '/api/v1/control/reviews/analytics',
      query: {
        if (from != null) 'from': from.toUtc().toIso8601String(),
        if (to != null) 'to': to.toUtc().toIso8601String(),
        'city': ?city,
        'categoryId': ?categoryId,
        'minReviews': '$minReviews',
        'top': '$top',
      },
    );
    List<Map<String, dynamic>> rows(String k) =>
        (j[k] as List<dynamic>).cast<Map<String, dynamic>>();
    final m = j['moderation'] as Map<String, dynamic>;
    return (
      total: j['total'] as int,
      average: (j['average'] as num?)?.toDouble(),
      delta: (j['delta'] as num?)?.toDouble(),
      positive: j['positive'] as int,
      neutral: j['neutral'] as int,
      negative: j['negative'] as int,
      withDispute: j['withDispute'] as int,
      bucket: j['bucket'] as String,
      distribution: [
        for (final d in rows('distribution'))
          (stars: d['stars'] as int, count: d['count'] as int),
      ],
      timeline: [
        for (final t in rows('timeline'))
          (
            date: DateTime.parse(t['date'] as String),
            average: (t['average'] as num?)?.toDouble(),
            reviews: t['reviews'] as int,
          ),
      ],
      topSpecialists: [
        for (final t in rows('topSpecialists'))
          (
            id: t['specialistId'] as String,
            name: t['name'] as String,
            specialty: t['specialtyRu'] as String?,
            average: (t['average'] as num?)?.toDouble(),
            reviews: t['reviews'] as int,
          ),
      ],
      moderation: (
        published: m['published'] as int,
        hidden: m['hidden'] as int,
        pending: m['pending'] as int,
      ),
      categories: [
        for (final c in rows('categories'))
          (
            id: c['categoryId'] as String?,
            titleRu: c['titleRu'] as String?,
            titleKk: c['titleKk'] as String?,
            titleEn: c['titleEn'] as String?,
            average: (c['average'] as num?)?.toDouble(),
            reviews: c['reviews'] as int,
            delta: (c['delta'] as num?)?.toDouble(),
          ),
      ],
    );
  }

  @override
  Future<List<ReviewReply>> replies(String reviewId) async {
    final out = await controlJson(send, timeout, () => _request('GET', '/api/v1/control/reviews/$reviewId/replies'));
    return [for (final r in (out! as List<dynamic>).cast<Map<String, dynamic>>()) ReviewReply.fromJson(r)];
  }

  @override
  Future<ReviewReply> reply(String reviewId, String body) async => ReviewReply.fromJson(
    await _call('POST', '/api/v1/control/reviews/$reviewId/replies', body: {'body': body.trim()}),
  );

  http.Request _request(String method, String path) =>
      http.Request(method, Uri.parse('$baseUrl$path'))..headers['Accept'] = 'application/json';
}
