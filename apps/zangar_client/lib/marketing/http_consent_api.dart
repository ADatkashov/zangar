import 'dart:convert';

import 'package:http/http.dart' as http;

import '../booking/booking_transport.dart';
import '../booking/http_backend.dart' show HttpBackend;
import 'consent_api.dart';

/// Wire side of the consent screen (`GET|PUT /api/v1/me/marketing/consent`). It reuses the HTTP backend's authorised
/// transport instead of growing `HttpBackend`, which is already over its size budget.
class HttpConsentApi implements ConsentApi {
  const HttpConsentApi(this.transport);

  factory HttpConsentApi.of(HttpBackend backend) => HttpConsentApi(BookingTransport(backend.baseUrl, backend.send, backend.timeout));

  final BookingTransport transport;

  @override
  Future<MarketingConsent> consent() async =>
      MarketingConsent.fromJson(await transport.json(() => transport.get(transport.uri('/api/v1/me/marketing/consent'))) as Map<String, dynamic>);

  @override
  Future<MarketingConsent> updateConsent({bool? push, int? quietStartMinute, int? quietEndMinute, int? maxPerWeek}) async =>
      MarketingConsent.fromJson(await transport.json(() => http.Request('PUT', transport.uri('/api/v1/me/marketing/consent'))
        ..headers.addAll(BookingTransport.jsonHeaders)
        ..body = jsonEncode({'push': ?push, 'quietStartMinute': ?quietStartMinute, 'quietEndMinute': ?quietEndMinute, 'maxPerWeek': ?maxPerWeek})) as Map<String, dynamic>);
}
