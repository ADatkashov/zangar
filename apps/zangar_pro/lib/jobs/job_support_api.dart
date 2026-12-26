import 'jobs_transport.dart';
import 'models.dart';
import 'package:zangar_design/zangar_design.dart';

class JobSupportApi {
  const JobSupportApi(this.transport);

  final JobsTransport transport;

  Future<List<ProDispute>> disputes() async {
    final body = await transport.request('GET', 'disputes');
    return [
      for (final j in body as List<dynamic>)
        ProDispute.fromJson(j as Map<String, dynamic>),
    ];
  }

  Future<List<ThreadMsg>> disputeMessages(String disputeId) =>
      _messages('disputes/$disputeId');

  Future<ThreadMsg> postDisputeMessage(
    String disputeId,
    String messageId,
    String body,
  ) => _post('disputes/$disputeId', messageId, body);

  Future<List<SupportReq>> supportRequests() async {
    final body = await transport.request('GET', 'support-requests');
    return [
      for (final j in body as List<dynamic>)
        _support(j as Map<String, dynamic>),
    ];
  }

  Future<SupportReq> createSupport(
    String id, {
    required String category,
    required String message,
    String? bookingId,
  }) async {
    final body = await transport.request(
      'PUT',
      'support-requests/$id',
      body: {'category': category, 'message': message, 'bookingId': ?bookingId},
      okStatus: 201,
      alsoOk: 200,
    );
    return _support(body as Map<String, dynamic>);
  }

  Future<List<ThreadMsg>> supportMessages(String supportId) =>
      _messages('support-requests/$supportId');

  Future<ThreadMsg> postSupportMessage(
    String supportId,
    String messageId,
    String body,
  ) => _post('support-requests/$supportId', messageId, body);

  Future<SupportReq> rescheduleRequest(
    String jobId, {
    required String requestedSlotIso,
    String? reason,
  }) async {
    final body = await transport.request(
      'POST',
      'jobs/$jobId/reschedule-request',
      body: {
        'requestedSlot': requestedSlotIso,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
      okStatus: 201,
    );
    return _support(body as Map<String, dynamic>);
  }

  Future<SupportReq> problemReport(
    String jobId, {
    required String reasonCode,
    required String comment,
  }) async {
    final body = await transport.request(
      'POST',
      'jobs/$jobId/problem',
      body: {'reason': reasonCode, 'comment': comment.trim()},
      okStatus: 201,
    );
    return _support(body as Map<String, dynamic>);
  }

  Future<List<ThreadMsg>> _messages(String thread) async {
    final body = await transport.request('GET', '$thread/messages');
    return [
      for (final j in body as List<dynamic>)
        _threadMsg(j as Map<String, dynamic>),
    ];
  }

  Future<ThreadMsg> _post(String thread, String messageId, String body) async {
    final r = await transport.request(
      'POST',
      '$thread/messages',
      body: {'id': messageId, 'body': body},
    );
    return _threadMsg(r as Map<String, dynamic>);
  }

  static ThreadMsg _threadMsg(Map<String, dynamic> j) => ThreadMsg(
    id: j['id'] as String,
    authorRole: j['authorRole'] as String,
    body: j['body'] as String,
    createdAt: CityTime.parse(j['createdAt'] as String),
  );

  static SupportReq _support(Map<String, dynamic> j) => SupportReq(
    id: j['id'] as String,
    category: j['category'] as String,
    bookingId: j['bookingId'] as String?,
    message: j['message'] as String,
    status: j['status'] as String,
    reply: j['reply'] as String?,
    createdAt: CityTime.parse(j['createdAt'] as String),
  );
}
