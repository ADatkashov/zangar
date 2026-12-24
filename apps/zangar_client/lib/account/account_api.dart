/// Account data behind the profile and settings screens: verified phone and avatar, the user's own reviews, account deletion.
library;

import 'dart:typed_data';

import '../checkout/checkout_api.dart' show PhotoUploader;

/// Phone is null when Identity has no verified number (or cannot be asked); avatar is null when no photo is set.
typedef ProfileDetails = ({String? phone, String? avatarUrl});

class MyReview {
  const MyReview({required this.orderId, required this.orderNumber, required this.serviceTitle, required this.rating, required this.createdAt, this.performerName, this.comment, this.published = false, this.reply});
  final String orderId;
  final String orderNumber;
  final String serviceTitle;
  final String? performerName;
  final int rating;
  final String? comment;
  final DateTime createdAt;
  final bool published;
  final String? reply;
}

/// A deletion request. [scheduledFor] is null when there is none pending.
class DeletionStatus {
  const DeletionStatus({this.scheduledFor});
  final DateTime? scheduledFor;
  bool get pending => scheduledFor != null;
}

/// The server refuses to delete an account that still has unfinished orders.
class ActiveOrdersException implements Exception {
  const ActiveOrdersException();
}

abstract interface class AccountApi {
  Future<ProfileDetails> profileDetails();
  Future<List<MyReview>> myReviews();
  Future<DeletionStatus> deletionStatus();
  Future<DeletionStatus> requestDeletion();
  Future<void> cancelDeletion();

  /// Uploads a new profile photo (ticket, direct upload, confirmation). The previous one stays until this succeeds.
  Future<void> uploadAvatar(Uint8List bytes, String contentType, PhotoUploader uploader);
  Future<void> removeAvatar();
}

/// Used when there is no backend (tests without one, unconfigured builds): every call fails honestly.
class NotConnectedAccountApi implements AccountApi {
  const NotConnectedAccountApi();
  Never _fail() => throw StateError('account API is not connected');
  @override
  Future<ProfileDetails> profileDetails() async => _fail();
  @override
  Future<List<MyReview>> myReviews() async => _fail();
  @override
  Future<DeletionStatus> deletionStatus() async => _fail();
  @override
  Future<DeletionStatus> requestDeletion() async => _fail();
  @override
  Future<void> cancelDeletion() async => _fail();
  @override
  Future<void> uploadAvatar(Uint8List bytes, String contentType, PhotoUploader uploader) async => _fail();
  @override
  Future<void> removeAvatar() async => _fail();
}

/// "+77011234567" -> "+7 701 123 45 67"; anything that is not a +7 mobile number is returned as it is.
String formatPhone(String phone) {
  final m = RegExp(r'^\+7(\d{3})(\d{3})(\d{2})(\d{2})$').firstMatch(phone);
  return m == null ? phone : '+7 ${m[1]} ${m[2]} ${m[3]} ${m[4]}';
}
