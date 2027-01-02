import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../orders/orders_api.dart';

typedef OnboardingData = Map<String, dynamic>;

class OnboardingException implements Exception {
  const OnboardingException(this.code);
  final String code;
}

class OnboardingApi {
  const OnboardingApi({required this.baseUrl, required this.send});

  final String baseUrl;
  final AuthorizedSend send;

  Future<OnboardingData> load() => _request('GET', '');

  /// The approved company's editable profile (`GET /partner/profile`); tenant resolved server-side.
  Future<OnboardingData> partnerProfile() => _request('GET', '/api/v1/partner/profile', absolutePath: true);

  /// Replaces the editable profile fields; legal identity fields are never sent.
  Future<OnboardingData> savePartnerProfile(Map<String, String?> fields) =>
      _request('PUT', '/api/v1/partner/profile', absolutePath: true, body: fields);

  /// Reserves an upload URL for a new logo of the approved company (OWNER only).
  Future<OnboardingData> reserveCompanyLogo(String contentType, int sizeBytes) => _request(
    'POST',
    '/api/v1/partner/profile/logo',
    absolutePath: true,
    body: {'contentType': contentType, 'sizeBytes': sizeBytes},
  );
  Future<void> confirmCompanyLogo(String contentType, int sizeBytes, String revision) => _request(
    'POST',
    '/api/v1/partner/profile/logo/confirm',
    absolutePath: true,
    body: {'contentType': contentType, 'sizeBytes': sizeBytes, 'revision': revision},
  );
  Future<OnboardingData> setup() => _request('GET', '/setup');
  Future<OnboardingData> edit() => _request('POST', '/edit');
  Future<OnboardingData> save(String section, Map<String, String?> fields) =>
      _request('PUT', '/$section', body: fields);
  Future<OnboardingData> submit(String key) =>
      _request('POST', '/submit', headers: {'Idempotency-Key': key});
  Future<OnboardingData> uploadLogo(Uint8List bytes) =>
      _request('PUT', '/logo', bytes: bytes);
  Future<OnboardingData> deleteLogo() => _request('DELETE', '/logo');

  Future<String> logoUrl() async =>
      (await _request('GET', '/logo'))['url'] as String;

  Future<void> contactSupport(String id, String message) async {
    await _request(
      'PUT',
      '/api/v1/me/support-requests/$id',
      absolutePath: true,
      body: {'category': 'app', 'message': message},
    );
  }

  Future<OnboardingData> _request(
    String method,
    String path, {
    Object? body,
    Uint8List? bytes,
    Map<String, String> headers = const {},
    bool absolutePath = false,
  }) async {
    final target = absolutePath ? path : '/api/v1/business-onboarding$path';
    final result = await send(() {
      final request = http.Request(method, Uri.parse('$baseUrl$target'))
        ..headers.addAll({'Accept': 'application/json', ...headers});
      if (bytes != null) {
        request.headers['Content-Type'] = 'application/octet-stream';
        request.bodyBytes = bytes;
      } else if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      return request;
    }).timeout(AppConfig.requestTimeout);
    final data = result.statusCode == 204 ? <String, dynamic>{} : jsonDecode(utf8.decode(result.bodyBytes));
    if (result.statusCode < 200 || result.statusCode >= 300) {
      throw OnboardingException(
        data is Map ? data['code']?.toString() ?? '' : '',
      );
    }
    return data as OnboardingData;
  }

  static String requestId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
