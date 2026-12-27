import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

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
    this.startsAt,
    this.endsAt,
    this.campaignId,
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

  /// Publication period, UTC; null means no bound.
  final DateTime? startsAt;
  final DateTime? endsAt;

  /// Campaign the banner belongs to; a save keeps it.
  final String? campaignId;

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
        'startsAt': startsAt?.toUtc().toIso8601String(),
        'endsAt': endsAt?.toUtc().toIso8601String(),
        'campaignId': campaignId,
      };
}

/// A presigned banner-image upload target (`ImageUpload` in the contract).
/// [uploadUrl] is a credential: never log or store it.
class BannerImageUpload {
  const BannerImageUpload({required this.uploadUrl, required this.revision});
  final String uploadUrl;
  final String revision;
}

abstract class BannersApi {
  Future<List<ControlBanner>> banners();
  Future<ControlBanner> saveBanner(ControlBanner banner);
  Future<BannerImageUpload> requestBannerImage(String id, {required String contentType, required int sizeBytes});
  Future<void> confirmBannerImage(String id, {required String contentType, required int sizeBytes, required String revision});
  Future<void> putBannerImageBytes(String uploadUrl, List<int> bytes, String contentType);
}

class HttpBannersApi implements BannersApi {
  HttpBannersApi({required this.baseUrl, required this.send, this.timeout = ControlTimeouts.coldStart});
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
        startsAt: j['startsAt'] == null ? null : DateTime.parse(j['startsAt'] as String).toUtc(),
        endsAt: j['endsAt'] == null ? null : DateTime.parse(j['endsAt'] as String).toUtc(),
        campaignId: j['campaignId'] as String?,
      );

  @override
  Future<List<ControlBanner>> banners() async => [
        for (final j in ((await _call('GET', '/api/v1/control/banners')) as List<dynamic>).cast<Map<String, dynamic>>()) _controlBanner(j),
      ];

  @override
  Future<BannerImageUpload> requestBannerImage(String id, {required String contentType, required int sizeBytes}) async {
    final body = await _call('POST', '/api/v1/control/banners/$id/image', {'contentType': contentType, 'sizeBytes': sizeBytes}) as Map<String, dynamic>;
    return BannerImageUpload(uploadUrl: body['uploadUrl'] as String, revision: body['revision'] as String);
  }

  @override
  Future<void> confirmBannerImage(String id, {required String contentType, required int sizeBytes, required String revision}) async {
    await _call('POST', '/api/v1/control/banners/$id/image/confirm', {'contentType': contentType, 'sizeBytes': sizeBytes, 'revision': revision});
  }

  @override
  Future<void> putBannerImageBytes(String uploadUrl, List<int> bytes, String contentType) async {
    final res = await http.put(Uri.parse(uploadUrl), headers: {'Content-Type': contentType}, body: bytes).timeout(timeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw StateError('banner image upload failed: ${res.statusCode}');
    }
  }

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
