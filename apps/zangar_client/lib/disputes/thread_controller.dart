import 'package:flutter/foundation.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../checkout/checkout_api.dart' show PhotoUploader;
import '../checkout/photo_io.dart';
import '../shell/address_book.dart' show AddressBook;
import 'threads_api.dart';

/// How many unattached thread photos the composer may hold (the server enforces the same limit per message).
const maxThreadPhotos = 5;
const maxThreadBody = 1000;

enum ThreadPhotoState { uploading, uploaded, failed }

class ThreadDraftPhoto {
  ThreadDraftPhoto({
    required this.localId,
    required this.bytes,
    required this.contentType,
  });
  final int localId;
  final Uint8List bytes;
  final String contentType;
  String? serverId;
  String? uploadUrl;
  ThreadPhotoState state = ThreadPhotoState.uploading;
  double progress = 0;
}

/// Why a message could not be sent (string keys of the screen's copy), or null on success.
enum ThreadSend {
  empty,
  photosBusy,
  photosFailed,
  invalidPhotos,
  frozen,
  failed,
  busy,
}

/// The state of one dispute or support thread screen: the server's messages, the composer's photo drafts
/// (uploaded before sending, like review photos) and the one message attempt that a retry replays.
/// Nothing is kept on the phone: a reload re-reads the thread from the server.
class ThreadController extends ChangeNotifier {
  ThreadController(
    this.api,
    this.ref, {
    required this.picker,
    required this.uploader,
    this._canPost = true,
  });

  final ThreadsApi api;
  final ThreadRef ref;
  final PhotoPicker picker;
  final PhotoUploader uploader;

  List<ThreadMessage> messages = const [];
  bool loading = true;
  bool failed = false;
  bool notFound = false;
  bool sending = false;
  bool cancelling = false;

  /// The composer is shown only while the server still accepts messages: an open dispute, or a support
  /// request (a consumer reply reopens it). A 409 from the server freezes the thread for good.
  bool _canPost;
  bool get canPost => _canPost;

  /// The server no longer accepts messages (learnt from outside this thread).
  void freeze() {
    if (!_canPost) return;
    _canPost = false;
    _touch();
  }

  final List<ThreadDraftPhoto> photos = [];
  String? notice;
  bool _disposed = false;
  int _seq = 0;
  int _photoSeq = 0;

  // The pending attempt: same body + same photos keeps the same client id, so a retry after a lost
  // response replays the stored message instead of duplicating it. Any change starts a new message.
  String? _pendingId;
  String? _pendingSignature;

  bool get photosBusy =>
      photos.any((p) => p.state == ThreadPhotoState.uploading);
  bool get photosFailed =>
      photos.any((p) => p.state == ThreadPhotoState.failed);
  bool get isDispute => ref is DisputeThreadRef;

  void _touch() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load({bool silent = false}) async {
    final seq = ++_seq;
    if (!silent) {
      loading = messages.isEmpty;
      failed = false;
      _touch();
    }
    try {
      final list = await api.threadMessages(ref);
      if (_disposed || seq != _seq) return;
      messages = list;
      failed = false;
      notFound = false;
    } on Object catch (e) {
      if (_disposed || seq != _seq) return;
      if (_status(e) == 404) {
        notFound = true;
      } else if (messages.isEmpty) {
        failed = true;
      }
    }
    loading = false;
    _touch();
  }

  /// A fresh short-lived read URL of one uploaded photo of this thread.
  Future<String> photoUrl(String photoId) => api.threadPhotoUrl(ref, photoId);

  Future<void> addPhoto(PhotoSource source) async {
    if (!_canPost || photos.length >= maxThreadPhotos) {
      notice = photos.length >= maxThreadPhotos ? 'thPhotoLimit' : null;
      _touch();
      return;
    }
    PickedPhoto? picked;
    try {
      final target = switch (ref) {
        DisputeThreadRef(:final disputeId) => 'dispute.$disputeId',
        SupportThreadRef(:final supportId) => 'support.$supportId',
      };
      picked = await picker.scopedTo(target).pick(source);
    } on Object {
      notice = 'thPhotoFailed';
      _touch();
      return;
    }
    if (picked == null || _disposed) return;
    if (picked.bytes.length > maxPhotoBytes) {
      notice = 'thPhotoTooBig';
      _touch();
      return;
    }
    final type = sniffImageType(picked.bytes);
    if (type == null) {
      notice = 'thPhotoBadType';
      _touch();
      return;
    }
    if (photos.length >= maxThreadPhotos || _disposed) return;
    notice = null;
    final item = ThreadDraftPhoto(
      localId: _photoSeq++,
      bytes: picked.bytes,
      contentType: type,
    );
    photos.add(item);
    _touch();
    await _upload(item);
  }

  /// Retries the upload of a failed draft photo. The reservation is reused when the server already issued
  /// one (a repeated PUT of the same bytes is harmless); nothing is reserved twice.
  Future<void> retryPhoto(ThreadDraftPhoto p) async {
    if (p.state != ThreadPhotoState.failed) return;
    p.state = ThreadPhotoState.uploading;
    p.progress = 0;
    _touch();
    await _upload(p);
  }

  /// Drops a draft photo locally. Thread photos have no delete endpoint: an unattached reservation
  /// simply expires server-side after 24 hours.
  void removePhoto(ThreadDraftPhoto p) {
    if (!photos.remove(p)) return;
    _touch();
  }

  Future<void> _upload(ThreadDraftPhoto p) async {
    try {
      if (p.serverId == null) {
        final ticket = await api.reserveThreadPhoto(
          ref,
          p.contentType,
          p.bytes.length,
        );
        p.serverId = ticket.id;
        p.uploadUrl = ticket.uploadUrl;
      }
      await uploader.put(p.uploadUrl!, p.bytes, p.contentType, (v) {
        if (_disposed || !photos.contains(p)) return;
        p.progress = v;
        notifyListeners();
      });
      if (!photos.contains(p) || _disposed) {
        return; // removed while uploading: the reservation expires unused
      }
      await api.confirmThreadPhoto(ref, p.serverId!);
      p.state = ThreadPhotoState.uploaded;
    } on BookingApiException catch (e) {
      if (e.code == 'photo_limit') {
        photos.remove(p);
        notice = 'thPhotoLimit';
      } else {
        p.state = ThreadPhotoState.failed;
      }
    } on Object {
      p.state = ThreadPhotoState.failed;
    }
    _touch();
  }

  List<String> get _photoIds => [
    for (final p in photos)
      if (p.serverId != null) p.serverId!,
  ];

  /// Sends the message once; a second tap while one is in flight is refused. On success the draft and the
  /// pending id are cleared; on failure both stay, so the retry replays instead of duplicating.
  Future<ThreadSend?> send(String body) async {
    if (sending) return ThreadSend.busy;
    if (!_canPost) return ThreadSend.frozen;
    final text = body.trim();
    if (text.isEmpty || text.runes.length > maxThreadBody) {
      return ThreadSend.empty;
    }
    if (photosBusy) return ThreadSend.photosBusy;
    if (photosFailed) return ThreadSend.photosFailed;
    final signature = '$text|${_photoIds.join(',')}';
    if (signature != _pendingSignature) {
      _pendingId = AddressBook.newId();
      _pendingSignature = signature;
    }
    sending = true;
    _touch();
    try {
      final posted = await api.postThreadMessage(
        ref,
        id: _pendingId!,
        body: text,
        photoIds: _photoIds,
      );
      _pendingId = null;
      _pendingSignature = null;
      photos.clear();
      if (!loading) _seq++; // a re-read started before this post would drop it
      messages = [...messages.where((m) => m.id != posted.id), posted];
      return null;
    } on BookingApiException catch (e) {
      if (e.status == 404) notFound = true;
      if (e.status == 409 && e.code == 'invalid_state') {
        _canPost = false; // decided dispute / foreign message id: the thread is frozen, reload to converge
        await load(silent: true);
        return ThreadSend.frozen;
      }
      if (e.status == 422 && e.code == 'invalid_photos') {
        return ThreadSend.invalidPhotos;
      }
      return ThreadSend.failed;
    } on Object {
      return ThreadSend.failed;
    } finally {
      sending = false;
      _touch();
    }
  }

  /// Withdraws the open dispute. On success the thread freezes and its status is answered; the caller
  /// reloads the order. Returns null on success, else the failure kind.
  Future<ThreadSend?> cancelDispute() async {
    final r = ref;
    if (r is! DisputeThreadRef || cancelling || !_canPost) {
      return ThreadSend.frozen;
    }
    cancelling = true;
    _touch();
    try {
      final status = await api.cancelDispute(r.bookingId, r.disputeId);
      if (status != 'open') _canPost = false;
      await load(silent: true);
      return null;
    } on BookingApiException catch (e) {
      if (e.status == 409 && e.code == 'invalid_state') {
        _canPost = false;
        await load(silent: true);
        return ThreadSend.frozen;
      }
      return ThreadSend.failed;
    } on Object {
      return ThreadSend.failed;
    } finally {
      cancelling = false;
      _touch();
    }
  }

  static int? _status(Object e) {
    try {
      return (e as dynamic).status as int?;
    } on Object {
      return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
