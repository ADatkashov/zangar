import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../jobs/photo_io.dart';
import 'photo_add_tile.dart';
import 'job_snapshot.dart';
import 'photo_grid.dart';
import 'photo_preview_screen.dart';
import 'photo_upload_error_dialog.dart';
import 'photo_upload_queue.dart';
import 'photo_upload_errors.dart';
import 'photo_viewer_screen.dart';
import 'pro_v31.dart';
import 'pro_unsaved_guard.dart';
import 'strings.dart';
enum _Phase { uploading, failed }

class _Upload {
  _Upload(this.id, this.kind, this.photo);
  final int id;
  final PhotoKind kind;
  final PickedPhoto photo;
  PhotoReservation? reservation; // kept across retries: the slot is reused until the server says it expired
  _Phase phase = _Phase.uploading;
  double progress = 0;
  String? errorKey;
}

/// Photo evidence of one job: pick (camera or gallery), preview, upload with progress, retry, server confirmation, view.
/// Nothing is shown as "uploaded" until the server confirmed the object in storage.
class PhotosSection extends StatefulWidget {
  const PhotosSection({
    super.key,
    required this.jobId,
    required this.status,
    required this.api,
    required this.picker,
    required this.uploader,
    required this.fixedKind,
    this.guarded = true,
    this.optional = false,
    this.onPendingChanged,
  });
  final String jobId;
  final JobStatus status;
  final JobsApi api;
  final PhotoPicker picker;
  final PhotoUploader uploader;

  /// The one kind this section lists and adds to.
  final PhotoKind fixedKind;

  /// False when the screen holding several sections guards leaving itself.
  final bool guarded;

  /// With nothing of its kind yet, only a quiet «add» line instead of a whole section.
  final bool optional;

  /// Number of photos not yet on the server.
  final ValueChanged<int>? onPendingChanged;

  @override
  State<PhotosSection> createState() => PhotosSectionState();
}

class PhotosSectionState extends State<PhotosSection> {
  List<JobPhoto> _photos = const [];
  final _uploads = <_Upload>[];
  int _nextId = 0;
  bool _errorDialogOpen = false;
  PhotoKind get _kind => widget.fixedKind;
  late bool _revealed = !widget.optional;
  String? _loadError;

  bool get _canAdd => widget.status == JobStatus.arrived || widget.status == JobStatus.inProgress;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PhotosSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) _load();
  }

  /// [silent]: a re-read after a signal keeps the grid (and its thumbnails) when nothing changed or it failed.
  Future<void> _load({bool silent = false}) async {
    try {
      final l = await widget.api.photos(widget.jobId);
      if (!mounted || (silent && _loadError == null && samePhotos(l, _photos))) return;
      setState(() {
        _photos = l;
        _loadError = null;
      });
    } catch (_) {
      if (mounted && !silent) setState(() => _loadError = 'photoLoadFailed');
    }
  }

  /// Forgets the photos that are not on the server yet; none of them is confirmed afterwards.
  void dropAll() {
    _uploads.clear();
    _queueChanged();
  }

  Future<void> _add(PhotoSource source) async {
    final picked = await _pickUsable(source);
    if (picked.isEmpty || !mounted) return;
    final kept = await Navigator.of(context).push<List<PickedPhoto>>(
      MaterialPageRoute(builder: (_) => PhotoPreviewScreen(photos: picked, kind: _kind, source: source)),
    );
    if (kept == null || !mounted) return;
    // An empty answer asks for another shot from the same place.
    if (kept.isEmpty) return _add(source);
    final batch = [for (final photo in kept) _Upload(_nextId++, _kind, photo)];
    setState(() => _uploads.addAll(batch));
    _queueChanged();
    // One at a time, and on to the end even if the screen is left; a cancelled row is skipped.
    for (final u in batch) {
      if (_uploads.contains(u)) await _run(u);
    }
  }

  /// What the server would accept, no more than the job still has room for. Says why anything was left out.
  Future<List<PickedPhoto>> _pickUsable(PhotoSource source) async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger.showSnackBar(SnackBar(content: Text(text)));
    final room = maxPhotosPerJob - _photos.length - _uploads.length;
    final picker = widget.picker is SystemPhotoPicker
        ? SystemPhotoPicker('${widget.jobId}.${_kind.name}')
        : widget.picker;
    final List<PickedPhoto> picked;
    try {
      picked = source == PhotoSource.gallery && picker is MultiPhotoPicker && room > 1
          ? await picker.pickMany(room)
          : [?await picker.pick(source)];
    } catch (_) {
      if (mounted) say(s['photoPickFailed']);
      return const [];
    }
    if (!mounted || picked.isEmpty) return const [];
    final typed = picked.where((p) => p.contentType != 'application/octet-stream').toList();
    final usable = typed.where((p) => p.bytes.length <= maxPhotoBytes).toList();
    final skipped = picked.length - usable.length;
    if (usable.isEmpty) {
      say(s[typed.isEmpty ? 'photoBadType' : 'photoTooBig']);
    } else if (skipped > 0) {
      say(s['photoSkipped'].replaceAll('{n}', '$skipped'));
    } else if (room > 0 && usable.length > room) {
      say(s['photoLimit']);
    }
    return room > 0 && usable.length > room ? usable.sublist(0, room) : usable;
  }

  Future<void> _run(_Upload u) async {
    final id = widget.jobId;
    u.phase = _Phase.uploading;
    u.errorKey = null;
    u.progress = 0;
    if (mounted) setState(() {});
    try {
      var r = u.reservation;
      if (r == null || !r.expiresAt.isAfter(DateTime.now())) {
        r = await widget.api.reservePhoto(id, kind: u.kind, contentType: u.photo.contentType, sizeBytes: u.photo.bytes.length);
        u.reservation = r;
      }
      // The specialist may drop the row at any await: a dropped photo must never become order evidence.
      if (!_uploads.contains(u)) return;
      await widget.uploader.put(r.uploadUrl, u.photo.bytes, u.photo.contentType, (p) {
        if (mounted) setState(() => u.progress = p);
      });
      if (!_uploads.contains(u)) return;
      await widget.api.confirmPhoto(id, r.photo.id);
      if (!mounted) return;
      _remove(u);
      await _load();
    } on JobsApiException catch (e) {
      if (e.photoExpired || e.notUploaded) u.reservation = null; // next retry reserves a fresh slot and sends the bytes again
      _fail(u, refusedUploadKey(e));
    } on PhotoUploadException catch (e) {
      if (e.status == 403) u.reservation = null; // the signed URL expired
      _fail(u, transferUploadKey(e));
    } catch (_) {
      _fail(u, 'photoUploadFailed');
    }
  }

  void _fail(_Upload u, String key) {
    if (!mounted || !_uploads.contains(u)) return;
    setState(() {
      u.phase = _Phase.failed;
      u.errorKey = key;
    });
    // One dialog at a time: the other failed rows of a batch keep their own retry button.
    if (_errorDialogOpen) return;
    _errorDialogOpen = true;
    unawaited(showUploadErrorDialog(context, key).then((retry) {
      _errorDialogOpen = false;
      if (retry == true && mounted && _uploads.contains(u)) _run(u);
    }));
  }

  Future<void> _chooseSource() async {
    final source = await showPhotoSourceSheet(context, _kind);
    if (source != null && mounted) await _add(source);
  }

  void _queueChanged() => widget.onPendingChanged?.call(_uploads.length);

  void _remove(_Upload u) {
    setState(() => _uploads.remove(u));
    _queueChanged();
  }

  Future<void> _view(JobPhoto p) async {
    final s = Strings.of(context);
    final shown = _photos.where((x) => x.status == PhotoStatus.uploaded && x.kind == _kind).toList();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoViewerScreen(
          count: shown.length,
          start: shown.indexWhere((x) => x.id == p.id),
          load: (i) => widget.api.photoViewUrl(widget.jobId, shown[i].id),
          label: (i) => photoLabel(s, shown, shown[i]),
          failure: s['photoViewFailed'],
          imageKey: const Key('photo-view'),
          retryKey: const Key('photo-view-retry'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {RealtimeTopics.order},
    bookingId: widget.jobId,
    onRefresh: () => _load(silent: true),
    // Ask before leaving with photos not yet on the server; a confirmed leave cancels them.
    child: ProV31(
      child: Builder(
        builder: (context) => widget.guarded
            ? ProUnsavedGuard(isDirty: () => _uploads.isNotEmpty, onDiscard: dropAll, child: _section(context))
            : _section(context),
      ),
    ),
  );

  Widget _section(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final visible = _photos.where((p) => p.status == PhotoStatus.uploaded && p.kind == _kind).toList();
    if (!_revealed && visible.isEmpty && _uploads.isEmpty) {
      if (!_canAdd) return const SizedBox.shrink();
      return TextButton.icon(
        key: Key('photo-kind-${_kind.name}'),
        onPressed: () => setState(() => _revealed = true),
        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        icon: const Icon(Icons.add, size: 20),
        label: Text(s['photoAddEvidence'], textAlign: TextAlign.center),
      );
    }
    final full = _photos.length + _uploads.length >= maxPhotosPerJob;
    final items = [
      for (final u in _uploads)
        UploadQueueItem(
          id: u.id,
          kindKey: u.kind.name,
          bytes: u.photo.bytes,
          progress: u.progress,
          errorKey: u.phase == _Phase.failed ? u.errorKey : null,
          onRetry: () => _run(u),
          onDrop: () => _remove(u),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Semantics(
          header: true,
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              s['photoSection_${_kind.name}'].replaceAll('{n}', '${visible.length}'),
              key: const Key('photos-counter'),
              style: ZV31Text.section.copyWith(color: z.ink),
            ),
          ),
        ),
        if (_loadError != null)
          Row(
            children: [
              Expanded(child: Text(s[_loadError!], style: ZV31Text.caption.copyWith(color: z.dangerFg))),
              TextButton(key: const Key('photos-reload'), onPressed: _load, child: Text(s['retry'])),
            ],
          ),
        if (!_canAdd && visible.isEmpty && _loadError == null) Text(s['photosEmpty'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        PhotoGrid(
          photos: visible,
          viewUrl: (p) => widget.api.photoViewUrl(widget.jobId, p.id),
          onOpen: _view,
          trailing: [
            for (final item in items) (side) => UploadTile(item: item, side: side),
            if (_canAdd && !full) (side) => PhotoAddTile(side: side, onTap: _chooseSource),
          ],
        ),
        if (_canAdd && full) Text(s['photoLimit'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        if (items.isNotEmpty) UploadQueue(items: items, uploaded: visible.length),
      ],
    );
  }
}
