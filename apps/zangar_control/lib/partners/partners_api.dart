import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';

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

abstract class PartnersApi {
  Future<List<Partner>> partners();
  Future<List<Specialist>> specialists(String partnerId);
  Future<Specialist> linkSpecialist(String partnerId, String specialistId, String memberSubject);

  /// Creates a partner tenant and ties its first business user (a Keycloak subject) to it. 409 when the user already has one.
  Future<Partner> createPartner({required String name, required String memberSubject});

  /// Adds a specialist to a partner. [memberSubject] is optional; without it the specialist cannot sign in yet.
  Future<Specialist> createSpecialist(String partnerId, {required String name, String? memberSubject});

  /// Marks the specialist profile as document-verified (or revokes it). Server owns the flag.
  Future<void> setSpecialistVerified(String specialistId, bool verified);

  /// Temporarily restricts (or unrestricts) the specialist account (ADR-011).
  Future<void> setSpecialistRestricted(String specialistId, bool restricted);
}

/// Control onboarding part of the Home Services contract (`/api/v1/control/partners`). Role and audience are enforced by the server.
class HttpPartnersApi implements PartnersApi {
  HttpPartnersApi({required this.baseUrl, required this.send, this.timeout = const Duration(seconds: 100)});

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
  Future<void> setSpecialistRestricted(String specialistId, bool restricted) async {
    await controlJson(send, timeout, () => _write('/api/v1/control/specialists/$specialistId/restriction', {'restricted': restricted}, method: 'PUT'));
  }

  static Specialist _specialist(Map<String, dynamic> j) => Specialist(
        id: j['id'] as String,
        name: j['name'] as String,
        linked: (j['linked'] as bool?) ?? false,
        verified: (j['verified'] as bool?) ?? false,
        restricted: (j['restricted'] as bool?) ?? false,
      );
}
