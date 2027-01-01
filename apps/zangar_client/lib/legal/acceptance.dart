import 'dart:convert';

import 'package:http/http.dart' as http;

import '../booking/booking_transport.dart';
import '../home/home_http.dart';

/// The version of the texts in `strings_legal.dart`, as the server names it. Change both together.
const shippedLegalVersion = 'draft-2026-12-23';

/// Home Services `/me/legal`.
abstract interface class LegalApi {
  Future<void> accept(String document, String version);
}

/// Null for a backend without it.
LegalApi? legalApi(Object api) => switch (api) {
      LegalApi own => own,
      HomeDelegate backend => HttpLegal(backend.homeHttp.transport),
      _ => null,
    };

class HttpLegal implements LegalApi {
  const HttpLegal(this.transport);
  final BookingTransport transport;

  @override
  Future<void> accept(String document, String version) async {
    await transport.json(
      () => http.Request('POST', transport.uri('/api/v1/me/legal/acceptances'))
        ..headers.addAll(BookingTransport.jsonHeaders)
        ..body = jsonEncode({'document': document, 'version': version}),
    );
  }
}

/// Records that both texts were accepted. No request depends on it, so a failure does not stop the person; the server
/// refuses a version that is no longer current.
Future<void> recordLegalAcceptance(LegalApi api) async {
  for (final document in const ['terms', 'privacy']) {
    try {
      await api.accept(document, shippedLegalVersion);
    } on Object {
      // Not recorded; the status endpoint keeps saying so.
    }
  }
}
