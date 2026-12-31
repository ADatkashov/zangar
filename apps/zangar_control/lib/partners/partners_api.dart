import 'dart:convert';

import 'package:http/http.dart' as http;

import '../restrictions/restrictions_api.dart';
import '../disputes/disputes_api.dart';
import 'performance.dart';
import '../net/control_timeouts.dart';

class Partner {
  const Partner({
    required this.id,
    required this.name,
    this.tradeName,
    this.city,
    this.phone,
    this.createdAt,
    this.servicesCount = 0,
    this.ordersCount = 0,
    this.specialistsCount = 0,
  });
  final String id;
  final String name;
  final String? tradeName;
  final String? city;
  final String? phone;
  final DateTime? createdAt;
  final int servicesCount;
  final int ordersCount;
  final int specialistsCount;
}

class Specialist {
  const Specialist({required this.id, required this.name, required this.linked, this.verified = false, this.restricted = false});
  final String id;
  final String name;

  /// Tied to a Keycloak account (can sign in to the Pro app).
  final bool linked;

  /// Documents/profile checked by Control (`PUT /control/specialists/{id}/verification`).
  final bool verified;

  /// Temporarily restricted by Control (ADR-011; support stays available).
  final bool restricted;

  Specialist copyWith({bool? verified, bool? restricted}) =>
      Specialist(id: id, name: name, linked: linked, verified: verified ?? this.verified, restricted: restricted ?? this.restricted);
}

/// A specialist in Control's global list (across all partner tenants).
/// The Keycloak subject is never exposed; [linked] tells whether one exists.
class GlobalSpecialist {
  const GlobalSpecialist({
    required this.id,
    required this.name,
    required this.partnerId,
    required this.partnerName,
    this.linked = false,
    this.active = true,
    this.verified = false,
    this.restricted = false,
    this.createdAt,
    this.phone,
    this.specialtyRu,
    this.specialtyKk,
    this.specialtyEn,
    this.available = true,
    this.city,
    this.rating,
    this.reviews = 0,
  });
  final String id;
  final String name;
  final String partnerId;
  final String partnerName;
  final bool linked;
  final bool active;
  final bool verified;
  final bool restricted;
  final DateTime? createdAt;
  final String? phone;
  final String? specialtyRu;
  final String? specialtyKk;
  final String? specialtyEn;

  /// Own on-shift switch (Pro self-service); read-only for Control.
  final bool available;

  /// Service city (slug) of the company and the average of published reviews; null on older servers.
  final String? city;
  final double? rating;
  final int reviews;

  String? specialty(String lang) => switch (lang) {
        'kk' => specialtyKk ?? specialtyRu,
        'en' => specialtyEn ?? specialtyRu,
        _ => specialtyRu,
      };

  GlobalSpecialist copyWith({bool? verified, bool? restricted, bool? linked}) => GlobalSpecialist(
        id: id,
        name: name,
        partnerId: partnerId,
        partnerName: partnerName,
        linked: linked ?? this.linked,
        active: active,
        verified: verified ?? this.verified,
        restricted: restricted ?? this.restricted,
        createdAt: createdAt,
        phone: phone,
        specialtyRu: specialtyRu,
        specialtyKk: specialtyKk,
        specialtyEn: specialtyEn,
        available: available,
        city: city,
        rating: rating,
        reviews: reviews,
      );
}

/// One membership change of a company. Actor and target are account or invitation ids: the contract carries no
/// names or phones.
class MemberChange {
  const MemberChange({
    required this.id,
    required this.actor,
    required this.action,
    required this.target,
    required this.occurredAt,
    this.role,
  });
  final int id;
  final String actor;
  final String action;
  final String target;
  final String? role;
  final DateTime occurredAt;
}

/// Read-only membership history of a company (permission AUDIT_READ), newest first.
abstract class MemberAuditApi {
  Future<List<MemberChange>> memberAudit(String partnerId, {required int limit});
}

/// One weekly working day of a specialist (times HH:mm, Asia/Almaty).
class ScheduleDay {
  const ScheduleDay({required this.weekday, required this.start, required this.end});
  final int weekday; // 1=Mon … 7=Sun
  final String start;
  final String end;
}

abstract class PartnersApi {
  Future<List<Partner>> partners();
  Future<List<GlobalSpecialist>> controlSpecialists();
  Future<List<ScheduleDay>> specialistSchedule(String specialistId);
  Future<List<Specialist>> specialists(String partnerId);
  Future<Specialist> linkSpecialist(String partnerId, String specialistId, String memberSubject);

  /// Creates a partner tenant and ties its first business user (a Keycloak subject) to it. 409 when the user already has one.
  Future<Partner> createPartner({required String name, required String memberSubject});

  /// Adds a specialist to a partner. [memberSubject] is optional; without it the specialist cannot sign in yet.
  Future<Specialist> createSpecialist(String partnerId, {required String name, String? memberSubject});

  /// Marks the specialist profile as document-verified (or revokes it). Server owns the flag.
  Future<void> setSpecialistVerified(String specialistId, bool verified);

  /// Temporarily restricts (or unrestricts) the specialist account (ADR-011).
  /// [terms] carries the mandatory reason; the explanation and expiry apply when restricting.
  Future<void> setSpecialistRestricted(String specialistId, bool restricted, RestrictionTerms terms);
}

/// Control onboarding part of the Home Services contract (`/api/v1/control/partners`). Role and audience are enforced by the server.
class HttpPartnersApi implements PartnersApi, PerformanceApi, MemberAuditApi {
  @override
  Future<List<MemberChange>> memberAudit(String partnerId, {required int limit}) async => [
    for (final j in await _list('/api/v1/control/partners/$partnerId/member-audit?limit=$limit'))
      MemberChange(
        id: (j['id'] as num).toInt(),
        actor: j['actor'] as String,
        action: j['action'] as String,
        target: j['target'] as String,
        role: j['role'] as String?,
        occurredAt: HttpDisputesApi.wall(j['occurredAt'] as String),
      ),
  ];

  @override
  Future<PerformanceReport> performance({required String id, required bool specialist}) async {
    final uri = Uri.parse('$baseUrl/api/v1/control/performance').replace(
      queryParameters: {if (specialist) 'specialistId': id else 'partnerId': id},
    );
    final value = await controlJson(send, timeout, () => http.Request('GET', uri)..headers['Accept'] = 'application/json');
    return PerformanceReport.fromJson(value as Map<String, dynamic>);
  }

  HttpPartnersApi({required this.baseUrl, required this.send, this.timeout = ControlTimeouts.coldStart});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  http.Request _write(String path, Map<String, Object?> body, {String method = 'POST'}) => http.Request(method, Uri.parse('$baseUrl$path'))
    ..headers['Accept'] = 'application/json'
    ..headers['Content-Type'] = 'application/json'
    ..body = jsonEncode(body);

  Future<List<dynamic>> _list(String path) async =>
      await controlJson(send, timeout, () => http.Request('GET', Uri.parse('$baseUrl$path'))
        ..headers['Accept'] = 'application/json') as List<dynamic>;

  @override
  Future<List<Partner>> partners() async => [
    for (final j in await _list('/api/v1/control/partners')) _partner(j as Map<String, dynamic>),
  ];

  static Partner _partner(Map<String, dynamic> j) => Partner(
        id: j['id'] as String,
        name: j['name'] as String,
        tradeName: j['tradeName'] as String?,
        city: j['city'] as String?,
        phone: j['phone'] as String?,
        createdAt: j['createdAt'] == null ? null : HttpDisputesApi.wall(j['createdAt'] as String),
        servicesCount: ((j['services'] as num?) ?? 0).toInt(),
        ordersCount: ((j['orders'] as num?) ?? 0).toInt(),
        specialistsCount: ((j['specialists'] as num?) ?? 0).toInt(),
      );

  @override
  Future<List<GlobalSpecialist>> controlSpecialists() async => [
        for (final j in await _list('/api/v1/control/specialists'))
          GlobalSpecialist(
            id: j['id'] as String,
            name: j['name'] as String,
            partnerId: j['partnerId'] as String,
            partnerName: j['partnerName'] as String,
            linked: (j['linked'] as bool?) ?? false,
            active: (j['active'] as bool?) ?? true,
            verified: (j['verified'] as bool?) ?? false,
            restricted: (j['restricted'] as bool?) ?? false,
            createdAt: j['createdAt'] == null ? null : HttpDisputesApi.wall(j['createdAt'] as String),
            city: j['city'] as String?,
            rating: (j['rating'] as num?)?.toDouble(),
            reviews: (j['reviews'] as num?)?.toInt() ?? 0,
            phone: j['phone'] as String?,
            specialtyRu: j['specialtyRu'] as String?,
            specialtyKk: j['specialtyKk'] as String?,
            specialtyEn: j['specialtyEn'] as String?,
            available: (j['available'] as bool?) ?? true,
          ),
      ];

  @override
  Future<List<ScheduleDay>> specialistSchedule(String specialistId) async {
    final j = await controlJson(send, timeout, () => http.Request('GET', Uri.parse('$baseUrl/api/v1/control/specialists/$specialistId/schedule'))
      ..headers['Accept'] = 'application/json') as Map<String, dynamic>;
    return [
      for (final d in (j['days'] as List<dynamic>).cast<Map<String, dynamic>>())
        ScheduleDay(
          weekday: (d['weekday'] as num).toInt(),
          start: d['start'] as String,
          end: d['end'] as String,
        ),
    ];
  }

  @override
  Future<List<Specialist>> specialists(String partnerId) async => [
    for (final j in await _list('/api/v1/control/partners/$partnerId/specialists'))
      _specialist(j as Map<String, dynamic>),
  ];

  @override
  Future<Specialist> linkSpecialist(String partnerId, String specialistId, String memberSubject) async {
    final j = await controlJson(send, timeout, () => _write(
      '/api/v1/control/partners/$partnerId/specialists/$specialistId/account',
      {'memberSubject': memberSubject.trim()},
      method: 'PUT',
    ));
    return _specialist(j as Map<String, dynamic>);
  }

  @override
  Future<Partner> createPartner({required String name, required String memberSubject}) async {
    final j = await controlJson(send, timeout, () => _write('/api/v1/control/partners', {'name': name.trim(), 'memberSubject': memberSubject.trim()})) as Map<String, dynamic>;
    return _partner(j);
  }

  @override
  Future<Specialist> createSpecialist(String partnerId, {required String name, String? memberSubject}) async {
    final subject = memberSubject?.trim() ?? '';
    final j = await controlJson(send, timeout, () => _write('/api/v1/control/partners/$partnerId/specialists', {'name': name.trim(), if (subject.isNotEmpty) 'memberSubject': subject})) as Map<String, dynamic>;
    return _specialist(j);
  }

  @override
  Future<void> setSpecialistVerified(String specialistId, bool verified) async {
    await controlJson(send, timeout, () => _write('/api/v1/control/specialists/$specialistId/verification', {'verified': verified}, method: 'PUT'));
  }

  @override
  Future<void> setSpecialistRestricted(String specialistId, bool restricted, RestrictionTerms terms) async {
    await controlJson(send, timeout, () => _write('/api/v1/control/specialists/$specialistId/restriction', {'restricted': restricted, ...restrictionFields(terms)}, method: 'PUT'));
  }

  static Specialist _specialist(Map<String, dynamic> j) => Specialist(
        id: j['id'] as String,
        name: j['name'] as String,
        linked: (j['linked'] as bool?) ?? false,
        verified: (j['verified'] as bool?) ?? false,
        restricted: (j['restricted'] as bool?) ?? false,
      );
}
