import 'dart:typed_data';

import 'package:zangar_client/account/account_api.dart';
import 'package:zangar_client/checkout/checkout_api.dart' show PhotoUploader;

/// Scripted account backend. [failure] is thrown by every call while set.
class FakeAccount implements AccountApi {
  Object? failure;
  bool pending = false;
  int requests = 0;
  String? phone = '+77011234567';
  String? avatarUrl;
  List<MyReview> reviews = [];

  void _check() {
    final f = failure;
    if (f != null) throw f;
  }

  DeletionStatus get _status => DeletionStatus(scheduledFor: pending ? DateTime(2027, 1, 23, 12) : null);

  @override
  Future<ProfileDetails> profileDetails() async {
    _check();
    return (phone: phone, avatarUrl: avatarUrl);
  }

  @override
  Future<List<MyReview>> myReviews() async {
    _check();
    return reviews;
  }

  @override
  Future<void> uploadAvatar(Uint8List bytes, String contentType, PhotoUploader uploader) async {
    _check();
    avatarUrl = 'https://example.invalid/avatar';
  }

  @override
  Future<void> removeAvatar() async {
    _check();
    avatarUrl = null;
  }

  @override
  Future<DeletionStatus> deletionStatus() async => _status;

  @override
  Future<DeletionStatus> requestDeletion() async {
    requests++;
    _check();
    pending = true;
    return _status;
  }

  @override
  Future<void> cancelDeletion() async {
    _check();
    pending = false;
  }
}
