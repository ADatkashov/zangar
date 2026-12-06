import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';

class Partner {
  const Partner({required this.id, required this.name});
  final String id;
  final String name;
}

class Specialist {
  const Specialist({required this.id, required this.name, required this.linked});
  final String id;
  final String name;

  /// Tied to a Keycloak account (can sign in to the Pro app).
  final bool linked;
}

abstract class PartnersApi {
  /// Creates a partner tenant and ties its first business user (a Keycloak subject) to it. 409 when the user already has one.
  Future<Partner> createPartner({required String name, required String memberSubject});

  /// Adds a specialist to a partner. [memberSubject] is optional; without it the specialist cannot sign in yet.
  Future<Specialist> createSpecialist(String partnerId, {required String name, String? memberSubject});
}

/// Control onboarding part of the Home Services contract (`/api/v1/control/partners`). Role and audience are enforced by the server.
class HttpPartnersApi implements PartnersApi {
  HttpPartnersApi({required this.baseUrl, required this.send, this.timeout = const Duration(seconds: 100)});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  http.Request _post(String path, Map<String, Object?> body) => http.Request('POST', Uri.parse('$baseUrl$path'))
    ..headers['Accept'] = 'application/json'
    ..headers['Content-Type'] = 'application/json'
    ..body = jsonEncode(body);

  @override
  Future<Partner> createPartner({required String name, required String memberSubject}) async {
    final j = await controlJson(send, timeout, () => _post('/api/v1/control/partners', {'name': name.trim(), 'memberSubject': memberSubject.trim()})) as Map<String, dynamic>;
    return Partner(id: j['id'] as String, name: j['name'] as String);
  }

  @override
  Future<Specialist> createSpecialist(String partnerId, {required String name, String? memberSubject}) async {
    final subject = memberSubject?.trim() ?? '';
    final j = await controlJson(send, timeout, () => _post('/api/v1/control/partners/$partnerId/specialists', {'name': name.trim(), if (subject.isNotEmpty) 'memberSubject': subject})) as Map<String, dynamic>;
    return Specialist(id: j['id'] as String, name: j['name'] as String, linked: (j['linked'] as bool?) ?? false);
  }
}
