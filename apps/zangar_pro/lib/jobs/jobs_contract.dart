import 'package:zangar_design/zangar_design.dart' show Feed;

import 'models.dart';
import 'time_off.dart';

export 'time_off.dart' show ProTimeOff;

abstract class JobsApi {
  Future<List<Job>> list();

  /// Returns the updated job, or [JobHandedBack] after `decline`.
  /// [declineReason]/[declineComment] are sent only for the decline action (ref 23):
  /// both optional for backward compatibility with older servers.
  Future<Object> act(
    String id,
    JobAction action, {
    String? declineReason,
    String? declineComment,
  });

  /// B2: opens (or reuses) a platform-mediated call session to this job's customer.
  Future<CallSession> requestCall(String jobId);

  /// Assignments and changes made by others on the specialist's jobs.
  Future<Feed> notifications();
  Future<void> markNotificationsRead();

  Future<List<Estimate>> estimates(String jobId);
  Future<Estimate> propose(
    String jobId, {
    required EstimateKind kind,
    required String title,
    required int amountTenge,
    String? note,
    List<EstimateLine> lines = const [],
  });
  Future<Estimate> withdraw(String jobId, String estimateId);

  // ---- specialist workspace (profile, reviews, disputes, support) ---------------------------------------------------

  Future<ProMe> me();

  /// B13: accepts a company invitation with this account's verified phone (auto-link).
  Future<ProMe> acceptInvite();

  Future<ProMe> setAvailability(bool available);

  /// The employing partner's working schedule (empty = every day within offer hours).
  Future<List<ProScheduleDay>> companySchedule();
  /// The specialist's current and future days off.
  Future<List<ProTimeOff>> timeOff();

  /// 422 `invalid_time_off`, 409 `too_many_periods`.
  Future<ProTimeOff> addTimeOff(DateTime startsOn, DateTime endsOn);

  /// 404 `time_off_not_found` when it is already gone.
  Future<void> removeTimeOff(String id);
  Future<List<ProReview>> reviews();
  Future<List<ProDispute>> disputes();
  Future<List<ThreadMsg>> disputeMessages(String disputeId);
  Future<ThreadMsg> postDisputeMessage(
    String disputeId,
    String messageId,
    String body,
  );

  Future<List<SupportReq>> supportRequests();
  Future<SupportReq> createSupport(
    String id, {
    required String category,
    required String message,
    String? bookingId,
  });
  Future<List<ThreadMsg>> supportMessages(String supportId);
  Future<ThreadMsg> postSupportMessage(
    String supportId,
    String messageId,
    String body,
  );

  /// Records a reschedule request for the company (the company decides); returns the created support request.
  Future<SupportReq> rescheduleRequest(
    String jobId, {
    required String requestedSlotIso,
    String? reason,
  });

  /// Records a problem report for the company; returns the created support request.
  Future<SupportReq> problemReport(
    String jobId, {
    required String reasonCode,
    required String comment,
  });

  Future<List<JobPhoto>> photos(String jobId);

  /// Reserves a slot (arrived or in_progress). 503 while the environment has no object storage; nothing is stored then.
  Future<PhotoReservation> reservePhoto(
    String jobId, {
    required PhotoKind kind,
    required String contentType,
    required int sizeBytes,
  });

  /// Asks the server to verify the object in storage; only then is the photo `uploaded`.
  Future<JobPhoto> confirmPhoto(String jobId, String photoId);

  /// Short-lived read URL of an uploaded photo.
  Future<String> photoViewUrl(String jobId, String photoId);
}
