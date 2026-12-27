import '../location/position.dart';
import 'jobs_transport.dart';

/// `PUT|DELETE /api/v1/pro/jobs/{id}/location`: the specialist's latest point on the way to an order.
class HttpLocationApi implements LocationSharingApi {
  HttpLocationApi({required String baseUrl, required AuthorizedSend send, Duration timeout = const Duration(seconds: 15)})
    : _transport = JobsTransport(baseUrl, send, timeout);

  final JobsTransport _transport;

  @override
  Future<void> share(String jobId, DevicePosition position) => _transport.request(
    'PUT',
    'jobs/$jobId/location',
    body: {
      'latitude': position.latitude,
      'longitude': position.longitude,
      'accuracyMeters': ?position.accuracyMeters,
    },
    okStatus: 204,
  );

  @override
  Future<void> remove(String jobId) => _transport.request('DELETE', 'jobs/$jobId/location', okStatus: 204);
}
