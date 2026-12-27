import 'jobs_transport.dart';
import 'models.dart';

class JobPhotoApi {
  const JobPhotoApi(this.transport);

  final JobsTransport transport;

  Future<List<JobPhoto>> photos(String jobId) async {
    final body = await transport.request('GET', 'jobs/$jobId/photos');
    return [
      for (final j in body as List<dynamic>) _photo(j as Map<String, dynamic>),
    ];
  }

  Future<PhotoReservation> reservePhoto(
    String jobId, {
    required PhotoKind kind,
    required String contentType,
    required int sizeBytes,
  }) async {
    final body = await transport.request(
      'POST',
      'jobs/$jobId/photos',
      body: {
        'kind': kind.name,
        'contentType': contentType,
        'sizeBytes': sizeBytes,
      },
      okStatus: 201,
    ) as Map<String, dynamic>;
    return PhotoReservation(
      photo: _photo(body['photo'] as Map<String, dynamic>),
      uploadUrl: body['uploadUrl'] as String,
      expiresAt: DateTime.parse(body['expiresAt'] as String),
    );
  }

  Future<JobPhoto> confirmPhoto(String jobId, String photoId) async {
    final body = await transport.request(
      'POST',
      'jobs/$jobId/photos/$photoId/confirm',
    );
    return _photo(body as Map<String, dynamic>);
  }

  Future<String> photoViewUrl(String jobId, String photoId) async {
    final body = await transport.request(
      'GET',
      'jobs/$jobId/photos/$photoId/view',
    );
    return (body as Map<String, dynamic>)['url'] as String;
  }

  static JobPhoto _photo(Map<String, dynamic> j) => JobPhoto(
    id: j['id'] as String,
    kind: PhotoKind.values.firstWhere(
      (k) => k.name == j['kind'],
      orElse: () => PhotoKind.evidence,
    ),
    status: j['status'] == 'uploaded'
        ? PhotoStatus.uploaded
        : PhotoStatus.requested,
    sizeBytes: (j['sizeBytes'] as num).toInt(),
  );
}
