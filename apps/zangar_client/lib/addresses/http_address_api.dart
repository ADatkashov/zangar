import 'dart:convert';

import 'package:http/http.dart' as http;

import '../booking/booking_transport.dart';
import 'address_api.dart';

class HttpAddressApi implements AddressApi {
  const HttpAddressApi(this.transport);

  static const path = '/api/v1/me/addresses';
  final BookingTransport transport;

  @override
  Future<List<SavedAddress>> listAddresses() async {
    final list = await transport.json(() => transport.get(transport.uri(path))) as List<dynamic>;
    return [for (final j in list) ?SavedAddress.fromJson(j)];
  }

  @override
  Future<void> putAddress(SavedAddress a) async {
    try {
      await transport.json(
        () => http.Request('PUT', transport.uri('$path/${a.id}'))
          ..headers['Content-Type'] = 'application/json'
          ..headers['Accept'] = 'application/json'
          ..body = jsonEncode(a.toWriteJson()),
      );
    } on BookingApiException catch (e) {
      if (e.status == 422 && e.code == 'address_limit') throw const AddressLimitReached();
      rethrow;
    }
  }

  @override
  Future<void> deleteAddress(String id) async {
    await transport.json(() => http.Request('DELETE', transport.uri('$path/$id'))..headers['Accept'] = 'application/json', ok: const {200, 204});
  }
}
