import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';

/// A Home banner as Control manages it (slots 083-084). Texts are trilingual;
/// [cities] is the comma-separated slug list, null/empty means all cities.
class ControlBanner {
  const ControlBanner({
    required this.id,
    required this.titleRu,
    required this.titleKk,
    required this.titleEn,
    this.subtitleRu = '',
    this.subtitleKk = '',
    this.subtitleEn = '',
    required this.ctaRu,
    required this.ctaKk,
    required this.ctaEn,
    required this.actionType, // catalog | category | service
    this.actionTarget,
    this.hasImage = false,
    this.sortOrder = 100,
    this.active = true,
    this.cities = '',
    this.createdAt,
  });
  final String id;
  final String titleRu;
  final String titleKk;
  final String titleEn;
  final String subtitleRu;
  final String subtitleKk;
  final String subtitleEn;
  final String ctaRu;
  final String ctaKk;
  final String ctaEn;
  final String actionType;
  final String? actionTarget;
  final bool hasImage;
  final int sortOrder;
  final bool active;
  final String cities;
  final DateTime? createdAt;

  String title(String lang) => switch (lang) {
        'kk' => titleKk,
        'en' => titleEn,
        _ => titleRu,
      };

  Map<String, Object?> toJson() => {
        'titleRu': titleRu.trim(),
        'titleKk': titleKk.trim(),
        'titleEn': titleEn.trim(),
        'subtitleRu': subtitleRu,
        'subtitleKk': subtitleKk,
        'subtitleEn': subtitleEn,
        'ctaRu': ctaRu.trim(),
        'ctaKk': ctaKk.trim(),
        'ctaEn': ctaEn.trim(),
        'actionType': actionType,
        'actionTarget': (actionTarget == null || actionTarget!.trim().isEmpty) ? null : actionTarget!.trim(),
        'sortOrder': sortOrder,
        'active': active,
        'cities': cities.trim().isEmpty ? null : [for (final s in cities.split(',').map((e) => e.trim())) if (s.isNotEmpty) s],
      };
}

abstract class BannersApi {
  Future<List<ControlBanner>> banners();
  Future<ControlBanner> saveBanner(ControlBanner banner);
}

class HttpBannersApi implements BannersApi {
  HttpBannersApi({required this.baseUrl, required this.send, this.timeout = const Duration(seconds: 100)});
  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Object?> _call(String method, String path, [Object? body]) => controlJson(send, timeout, () {
        final r = http.Request(method, Uri.parse('$baseUrl$path'))..headers['Accept'] = 'application/json';
        if (body != null) {
          r.headers['Content-Type'] = 'application/json';
          r.body = jsonEncode(body);
        }
        return r;
      });

  static ControlBanner _controlBanner(Map<String, dynamic> j) => ControlBanner(
        id: j['id'] as String,
        titleRu: j['titleRu'] as String,
        titleKk: j['titleKk'] as String,
        titleEn: j['titleEn'] as String,
        subtitleRu: (j['subtitleRu'] as String?) ?? '',
        subtitleKk: (j['subtitleKk'] as String?) ?? '',
        subtitleEn: (j['subtitleEn'] as String?) ?? '',
        ctaRu: j['ctaRu'] as String,
        ctaKk: j['ctaKk'] as String,
        ctaEn: j['ctaEn'] as String,
        actionType: j['actionType'] as String,
        actionTarget: j['actionTarget'] as String?,
        hasImage: (j['hasImage'] as bool?) ?? false,
        sortOrder: ((j['sortOrder'] as num?) ?? 100).toInt(),
        active: (j['active'] as bool?) ?? true,
        cities: (j['cities'] as String?) ?? '',
        createdAt: j['createdAt'] == null ? null : HttpDisputesApi.wall(j['createdAt'] as String),
      );

  @override
  Future<List<ControlBanner>> banners() async => [
        for (final j in ((await _call('GET', '/api/v1/control/banners')) as List<dynamic>).cast<Map<String, dynamic>>()) _controlBanner(j),
      ];

  @override
  Future<ControlBanner> saveBanner(ControlBanner banner) async {
    final isNew = banner.id.isEmpty;
    final r = await _call(
      isNew ? 'POST' : 'PUT',
      isNew ? '/api/v1/control/banners' : '/api/v1/control/banners/${banner.id}',
      banner.toJson(),
    );
    return _controlBanner(r as Map<String, dynamic>);
  }
}
