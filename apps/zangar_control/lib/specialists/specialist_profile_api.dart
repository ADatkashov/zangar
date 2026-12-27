import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

/// A document of a specialist (slot 028). The intake lives in the Pro app, so the list is empty until a specialist uploads one.
class SpecialistDocument {
  const SpecialistDocument({required this.id, required this.kind, required this.status, required this.createdAt, this.decidedAt});

  factory SpecialistDocument.fromJson(Map<String, dynamic> j) => SpecialistDocument(
    id: j['id'] as String,
    kind: j['kind'] as String,
    status: j['status'] as String,
    createdAt: DateTime.parse(j['createdAt'] as String),
    decidedAt: j['decidedAt'] == null ? null : DateTime.parse(j['decidedAt'] as String),
  );

  final String id;
  final String kind;

  /// pending | approved | rejected
  final String status;
  final DateTime createdAt;
  final DateTime? decidedAt;
}

/// The specialist profile with counters computed from real orders and reviews (`GET /control/specialists/{id}/profile`).
class SpecialistProfile {
  const SpecialistProfile({
    required this.id,
    required this.name,
    required this.partnerId,
    required this.partnerName,
    required this.active,
    required this.verified,
    required this.restricted,
    required this.available,
    required this.createdAt,
    required this.orders,
    required this.completed,
    required this.cancelled,
    required this.reviews,
    required this.documents,
    this.phone,
    this.specialtyRu,
    this.specialtyKk,
    this.specialtyEn,
    this.experienceYears,
    this.city,
    this.lastActivityAt,
    this.successPercent,
    this.rating,
  });

  factory SpecialistProfile.fromJson(Map<String, dynamic> j) => SpecialistProfile(
    id: j['id'] as String,
    name: j['name'] as String,
    phone: j['phone'] as String?,
    specialtyRu: j['specialtyRu'] as String?,
    specialtyKk: j['specialtyKk'] as String?,
    specialtyEn: j['specialtyEn'] as String?,
    experienceYears: (j['experienceYears'] as num?)?.toInt(),
    partnerId: j['partnerId'] as String,
    partnerName: j['partnerName'] as String,
    city: j['city'] as String?,
    active: j['active'] as bool,
    verified: j['verified'] as bool,
    restricted: j['restricted'] as bool,
    available: j['available'] as bool,
    createdAt: DateTime.parse(j['createdAt'] as String),
    lastActivityAt: j['lastActivityAt'] == null ? null : DateTime.parse(j['lastActivityAt'] as String),
    orders: (j['orders'] as num).toInt(),
    completed: (j['completed'] as num).toInt(),
    cancelled: (j['cancelled'] as num).toInt(),
    successPercent: (j['successPercent'] as num?)?.toInt(),
    rating: (j['rating'] as num?)?.toDouble(),
    reviews: (j['reviews'] as num).toInt(),
    documents: [for (final d in (j['documents'] as List<dynamic>).cast<Map<String, dynamic>>()) SpecialistDocument.fromJson(d)],
  );

  final String id;
  final String name;
  final String? phone;
  final String? specialtyRu;
  final String? specialtyKk;
  final String? specialtyEn;
  final int? experienceYears;
  final String partnerId;
  final String partnerName;
  final String? city;
  final bool active;
  final bool verified;
  final bool restricted;
  final bool available;
  final DateTime createdAt;
  final DateTime? lastActivityAt;
  final int orders;
  final int completed;
  final int cancelled;

  /// completed / (completed + cancelled); null before the first finished order.
  final int? successPercent;

  /// Null without published reviews.
  final double? rating;
  final int reviews;
  final List<SpecialistDocument> documents;

  String? specialty(String lang) => switch (lang) {
    'kk' => specialtyKk ?? specialtyRu,
    'en' => specialtyEn ?? specialtyRu,
    _ => specialtyRu,
  };
}

abstract interface class SpecialistProfileApi {
  /// 404 `specialist_not_found`.
  Future<SpecialistProfile> profile(String id);

  /// Edits the name, the three specialty labels and the experience. A blank specialty or null experience clears it.
  Future<SpecialistProfile> edit(
    String id, {
    required String name,
    String? specialtyRu,
    String? specialtyKk,
    String? specialtyEn,
    int? experienceYears,
  });

  /// Deactivates or reactivates. 409 `has_open_jobs` while live jobs exist. Idempotent.
  Future<SpecialistProfile> setActive(String id, {required bool active});
}

/// Mixed into the Control clients that already own the base URL and the authorised sender.
mixin SpecialistProfileFetch implements SpecialistProfileApi {
  String get baseUrl;
  AuthorizedSend get send;
  Duration get timeout;

  Future<SpecialistProfile> _call(String method, String path, [Object? body]) async {
    final out = await controlJson(send, timeout, () {
      final r = http.Request(method, Uri.parse('$baseUrl$path'))..headers['Accept'] = 'application/json';
      if (body != null) {
        r.headers['Content-Type'] = 'application/json';
        r.body = jsonEncode(body);
      }
      return r;
    });
    return SpecialistProfile.fromJson(out! as Map<String, dynamic>);
  }

  @override
  Future<SpecialistProfile> profile(String id) => _call('GET', '/api/v1/control/specialists/$id/profile');

  @override
  Future<SpecialistProfile> edit(
    String id, {
    required String name,
    String? specialtyRu,
    String? specialtyKk,
    String? specialtyEn,
    int? experienceYears,
  }) {
    String? clean(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
    return _call('PUT', '/api/v1/control/specialists/$id/profile', {
      'name': name.trim(),
      'specialtyRu': ?clean(specialtyRu),
      'specialtyKk': ?clean(specialtyKk),
      'specialtyEn': ?clean(specialtyEn),
      'experienceYears': ?experienceYears,
    });
  }

  @override
  Future<SpecialistProfile> setActive(String id, {required bool active}) =>
      _call('PUT', '/api/v1/control/specialists/$id/active', {'active': active});
}

class HttpSpecialistProfileApi with SpecialistProfileFetch {
  HttpSpecialistProfileApi({required this.baseUrl, required this.send, this.timeout = ControlTimeouts.standard});

  @override
  final String baseUrl;
  @override
  final AuthorizedSend send;
  @override
  final Duration timeout;
}
