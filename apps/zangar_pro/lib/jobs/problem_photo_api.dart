part of 'jobs_api.dart';

/// The customer's own photos of the problem, readable by the assigned specialist.
abstract class JobProblemPhotoApi {
  /// Ids of the uploaded photos, in the server's order.
  Future<List<String>> problemPhotos(String jobId);

  /// A short-lived view link; never stored.
  Future<String> problemPhotoUrl(String jobId, String photoId);
}

/// The problem-photo calls of a host: the real jobs API shares its session; test doubles implement [JobProblemPhotoApi].
JobProblemPhotoApi? problemPhotosOf(JobsApi api) => switch (api) {
  JobProblemPhotoApi p => p,
  HttpJobsApi h => HttpJobProblemPhotoApi(h),
  _ => null,
};

class HttpJobProblemPhotoApi implements JobProblemPhotoApi {
  const HttpJobProblemPhotoApi(this._api);
  final HttpJobsApi _api;

  @override
  Future<List<String>> problemPhotos(String jobId) async {
    final body = await _api._transport.request('GET', 'jobs/$jobId/problem-photos');
    return [
      for (final j in body as List<dynamic>)
        if ((j as Map<String, dynamic>)['status'] == 'uploaded') j['id'] as String,
    ];
  }

  @override
  Future<String> problemPhotoUrl(String jobId, String photoId) async {
    final body = await _api._transport.request('GET', 'jobs/$jobId/problem-photos/$photoId/view');
    return (body as Map<String, dynamic>)['url'] as String;
  }
}
