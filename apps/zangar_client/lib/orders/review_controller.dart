import 'package:flutter/foundation.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../checkout/checkout_api.dart' show PhotoUploader;
import '../checkout/photo_io.dart';
import 'orders_api.dart';
import 'orders_models.dart';

const maxReviewPhotos = 5;
const maxReviewComment = 500;

enum ReviewPhotoState { uploading, uploaded, failed }

class ReviewPhotoItem {
  ReviewPhotoItem({required this.localId, required this.bytes, required this.contentType});
  final int localId;
  final Uint8List bytes;
  final String contentType;
  String? serverId;
  ReviewPhotoState state = ReviewPhotoState.uploading;
  double progress = 0;
}

/// Why the review cannot be sent (string key of the screen's copy), or the final outcome.
enum ReviewSend { sent, ratingRequired, photosBusy, photosFailed, tooLong, already, notAllowed, blocked, failed, busy }

/// The draft of one review: rating, text, three independent criteria and photos uploaded to Object Storage before the review is sent.
/// A failed send keeps everything the user typed and uploaded. A double tap sends once.
class ReviewController extends ChangeNotifier {
  ReviewController(this.api, this.orderId, {required this.picker, required this.uploader});

  final OrdersApi api;
  final String orderId;
  final PhotoPicker picker;
  final PhotoUploader uploader;

  int rating = 0;
  String comment = '';
  bool punctual = false;
  bool quality = false;
  bool tidy = false;
  final List<ReviewPhotoItem> photos = [];
  String? notice;
  bool sending = false;
  OrderReviewData? result;
  bool _disposed = false;
  int _seq = 0;
  final Set<String> _pendingDeletes = {};

  bool get photosBusy => photos.any((p) => p.state == ReviewPhotoState.uploading);
  bool get photosFailed => photos.any((p) => p.state == ReviewPhotoState.failed);

  void _touch() {
    if (!_disposed) notifyListeners();
  }

  void setRating(int v) {
    rating = v;
    notice = null;
    _touch();
  }

  void setComment(String v) {
    comment = v;
    _touch();
  }

  void setPunctual(bool v) {
    punctual = v;
    _touch();
  }

  void setQuality(bool v) {
    quality = v;
    _touch();
  }

  void setTidy(bool v) {
    tidy = v;
    _touch();
  }

  Future<void> addPhoto(PhotoSource source) async {
    if (photos.length >= maxReviewPhotos) {
      notice = 'rvPhotoLimit';
      _touch();
      return;
    }
    PickedPhoto? picked;
    try {
      picked = await picker.scopedTo('review.$orderId').pick(source);
    } on Object {
      notice = 'rvPhotoFailed';
      _touch();
      return;
    }
    if (picked == null || _disposed) return;
    if (picked.bytes.length > maxPhotoBytes) {
      notice = 'rvPhotoTooBig';
      _touch();
      return;
    }
    final type = sniffImageType(picked.bytes);
    if (type == null) {
      notice = 'rvPhotoBadType';
      _touch();
      return;
    }
    if (photos.length >= maxReviewPhotos) return;
    notice = null;
    final item = ReviewPhotoItem(localId: _seq++, bytes: picked.bytes, contentType: type);
    photos.add(item);
    _touch();
    await _upload(item);
  }

  Future<void> retryPhoto(ReviewPhotoItem p) async {
    if (p.state != ReviewPhotoState.failed) return;
    final old = p.serverId;
    p.serverId = null;
    p.state = ReviewPhotoState.uploading;
    p.progress = 0;
    _touch();
    if (old != null) await _delete(old);
    await _upload(p);
  }

  Future<void> _upload(ReviewPhotoItem p) async {
    try {
      final ticket = await api.reserveReviewPhoto(p.contentType, p.bytes.length);
      p.serverId = ticket.id;
      await uploader.put(ticket.uploadUrl, p.bytes, p.contentType, (v) {
        if (_disposed || !photos.contains(p)) return;
        p.progress = v;
        notifyListeners();
      });
      if (!photos.contains(p)) {
        await _delete(ticket.id); // removed while uploading
        return;
      }
      await api.confirmReviewPhoto(ticket.id);
      p.state = ReviewPhotoState.uploaded;
    } on BookingApiException catch (e) {
      if (e.code == 'photo_limit') {
        photos.remove(p);
        notice = 'rvPhotoLimit';
      } else {
        p.state = ReviewPhotoState.failed;
      }
    } on Object {
      p.state = ReviewPhotoState.failed;
    }
    _touch();
  }

  void removePhoto(ReviewPhotoItem p) {
    if (!photos.remove(p)) return;
    final id = p.serverId;
    if (id != null) _delete(id);
    _touch();
  }

  Future<void> _delete(String id) async {
    try {
      await api.deleteReviewPhoto(id);
      _pendingDeletes.remove(id);
    } on Object {
      _pendingDeletes.add(id); // the server also purges stale reservations
    }
  }

  /// Sends the review once. The same call while one is in flight returns [ReviewSend.busy].
  Future<ReviewSend> submit() async {
    if (sending) return ReviewSend.busy;
    if (rating < 1) return ReviewSend.ratingRequired;
    if (comment.trim().runes.length > maxReviewComment) return ReviewSend.tooLong;
    if (photosBusy) return ReviewSend.photosBusy;
    if (photosFailed) return ReviewSend.photosFailed;
    sending = true;
    _touch();
    try {
      result = await api.submitOrderReview(
        orderId,
        rating: rating,
        comment: comment,
        punctual: punctual,
        quality: quality,
        tidy: tidy,
        photoIds: [for (final p in photos) if (p.serverId != null) p.serverId!],
      );
      return ReviewSend.sent;
    } on BookingApiException catch (e) {
      if (e.code == 'account_blocked') return ReviewSend.blocked;
      if (e.status == 409 && e.code == 'already_reviewed') return ReviewSend.already;
      if (e.status == 409) return ReviewSend.notAllowed;
      return ReviewSend.failed;
    } on Object {
      return ReviewSend.failed;
    } finally {
      sending = false;
      _touch();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
