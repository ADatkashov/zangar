import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

typedef ApplicationData = Map<String, dynamic>;

class ApplicationsApi {
  const ApplicationsApi({required this.baseUrl, required this.send});
  final String baseUrl;
  final AuthorizedSend send;

  Future<Object?> _request(String path, {ApplicationData? body}) =>
      controlJson(send, ControlTimeouts.coldStart, () {
        final request = http.Request(
          body == null ? 'GET' : 'POST',
          Uri.parse('$baseUrl/api/v1/control/business-applications$path'),
        )..headers['Accept'] = 'application/json';
        if (body != null) {
          request.headers['Content-Type'] = 'application/json';
          request.body = jsonEncode(body);
        }
        return request;
      });

  Future<List<ApplicationData>> list({int page = 0, int size = 50}) async =>
      (await _request('?page=$page&size=$size') as List)
          .cast<ApplicationData>();

  Future<ApplicationData> get(String id) async =>
      await _request('/$id') as ApplicationData;

  Future<List<ApplicationData>> history(String id) async =>
      (await _request('/$id/history') as List).cast<ApplicationData>();

  Future<String> logo(String id) async =>
      (await _request('/$id/logo') as ApplicationData)['url'] as String;

  Future<ApplicationData> decide(
    String id, {
    required String action,
    required String submissionId,
    bool authorityVerified = false,
    String? reason,
    List<String>? corrections,
    String? correctionStage,
  }) async => await _request(
    '/$id/decision',
    body: {
      'action': action,
      'submissionId': submissionId,
      'authorityVerified': authorityVerified,
      'reason': reason,
      'corrections': corrections,
      'correctionStage': correctionStage,
    },
  ) as ApplicationData;
}
