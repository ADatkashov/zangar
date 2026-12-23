import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';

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

/// Rating analytics over published reviews (slot 080).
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
});

abstract interface class ReviewInsightsApi {
  Future<ComplaintPage> complaints({
    String? status,
    String? reason,
    String? priority,
    String query = '',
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

  Future<RatingAnalytics> analytics({
    DateTime? from,
    DateTime? to,
    int minReviews = 20,
  });
}

class HttpReviewInsightsApi implements ReviewInsightsApi {
  HttpReviewInsightsApi({
    required this.baseUrl,
    required this.send,
    this.timeout = const Duration(seconds: 20),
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
    int limit = 20,
    int offset = 0,
  }) async {
    final j = await _call(
      'GET',
      '/api/v1/control/review-complaints',
      query: {
        if (status != null) 'status': status,
        if (reason != null) 'reason': reason,
        if (priority != null) 'priority': priority,
        if (query.trim().isNotEmpty) 'q': query.trim(),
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
    int minReviews = 20,
  }) async {
    final j = await _call(
      'GET',
      '/api/v1/control/reviews/analytics',
      query: {
        if (from != null) 'from': from.toUtc().toIso8601String(),
        if (to != null) 'to': to.toUtc().toIso8601String(),
        'minReviews': '$minReviews',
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
    );
  }
}
