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
import 'photo_hint.dart';
import 'photo_preview_screen.dart';
import 'photo_thumb.dart';
import 'photo_upload_error_dialog.dart';
import 'photo_upload_queue.dart';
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
    this.fixedKind,
    this.onVisibleCountChanged,
    this.onQueueChanged,
  });
  final String jobId;
  final JobStatus status;
  final JobsApi api;
  final PhotoPicker picker;
  final PhotoUploader uploader;

  /// Locks the section to one kind (refs 46/52 dedicated screens): the kind
  /// segmented control is hidden and only that kind's photos are listed.
  final PhotoKind? fixedKind;

  /// Called with the uploaded count of the current kind after every load.
  final ValueChanged<int>? onVisibleCountChanged;

  /// Dedicated screens only: true while the upload queue replaces the photo list (ref 50).
  final ValueChanged<bool>? onQueueChanged;

  @override
  State<PhotosSection> createState() => _PhotosSectionState();
}

class _PhotosSectionState extends State<PhotosSection> {
  List<JobPhoto> _photos = const [];
  final _uploads = <_Upload>[];
  int _nextId = 0;
  bool _errorDialogOpen = false;
  late PhotoKind _kind =
      widget.fixedKind ??
      (widget.status == JobStatus.inProgress ? PhotoKind.after : PhotoKind.before);
  String? _loadError;

  bool get _canAdd => widget.status == JobStatus.arrived || widget.status == JobStatus.inProgress;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PhotosSection old) {
    super.didUpdateWidget(old);
    if (old.status != widget.status) {
      _kind =
          widget.fixedKind ??
          (widget.status == JobStatus.inProgress ? PhotoKind.after : _kind);
      _load();
    }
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
      widget.onVisibleCountChanged?.call(
        l.where((p) => p.kind == _kind && p.status == PhotoStatus.uploaded).length,
      );
    } catch (_) {
      if (mounted && !silent) setState(() => _loadError = 'photoLoadFailed');
    }
  }

  Future<void> _add(PhotoSource source) async {
    final picked = await _pickUsable(source);
    if (picked.isEmpty || !mounted) return;
    final kept = await Navigator.of(context).push<List<PickedPhoto>>(
      MaterialPageRoute(builder: (_) => PhotoPreviewScreen(photos: picked, kind: _kind)),
    );
    if (kept == null || kept.isEmpty || !mounted) return;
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
      _fail(u, e.storageUnavailable ? 'photoStorageOff' : e.photoLimit ? 'photoLimit' : e.invalidState ? 'photoStageOver' : 'photoUploadFailed');
    } on PhotoUploadException catch (e) {
      if (e.status == 403) u.reservation = null; // the signed URL expired
      _fail(u, e.status == 0 ? 'photoOffline' : 'photoUploadFailed');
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
    final source = await showPhotoSourceSheet(context);
    if (source != null && mounted) await _add(source);
  }

  void _queueChanged() => widget.onQueueChanged?.call(_uploads.isNotEmpty);

  void _remove(_Upload u) {
    setState(() => _uploads.remove(u));
    _queueChanged();
  }

  Future<void> _view(JobPhoto p) async {
    final s = Strings.of(context);
    try {
      final url = await widget.api.photoViewUrl(widget.jobId, p.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Semantics(image: true, label: photoLabel(s, _photos, p), child: Image.network(url, key: const Key('photo-view'), fit: BoxFit.contain, errorBuilder: (_, _, _) => Text(s['photoViewFailed']))),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s['close']))],
        ),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['photoViewFailed'])));
    }
  }

  Widget? _hint(bool uploading, bool empty) {
    if (uploading) return const PhotoUploadingHint();
    return _canAdd && empty ? PhotoHint(kind: _kind) : null;
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {RealtimeTopics.order},
    bookingId: widget.jobId,
    onRefresh: () => _load(silent: true),
    // Leaving drops the rows that have not reached the server, so ask first while any is left.
    child: ProUnsavedGuard(isDirty: () => _uploads.isNotEmpty, child: _section(context)),
  );

  Widget _section(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final visible = _photos
        .where(
          (p) =>
              p.status == PhotoStatus.uploaded &&
              (widget.fixedKind == null || p.kind == widget.fixedKind),
        )
        .toList();
    if (!_canAdd && visible.isEmpty) return const SizedBox.shrink();
    final queueOnly = widget.fixedKind != null && _uploads.isNotEmpty;
    final uploading = _uploads.any((u) => u.phase == _Phase.uploading);
    // the ref 52 tile replaces the two source buttons once photos exist
    final showTile = visible.isNotEmpty && !queueOnly && _canAdd && widget.fixedKind != null && _photos.length + _uploads.length < maxPhotosPerJob;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Ref 46: on a dedicated stage screen the hint sits above the counter.
        if (widget.fixedKind != null) ?_hint(queueOnly && uploading, visible.isEmpty),
        if (!queueOnly) PhotosHeader(
          title: widget.fixedKind != null ? s['photosList_${widget.fixedKind!.name}'] : s['photosTitle'],
          count: widget.fixedKind != null ? _photos.where((p) => p.status == PhotoStatus.uploaded).length : null,
          max: widget.fixedKind != null ? maxPhotosPerJob : null,
        ),
        const SizedBox(height: ZSpace.sm),
        if (widget.fixedKind == null) ?_hint(false, true),
        if (_loadError != null)
          Row(children: [
            Expanded(child: Text(s[_loadError!], style: t.bodyMedium?.copyWith(color: z.danger))),
            TextButton(key: const Key('photos-reload'), onPressed: _load, child: Text(s['retry'])),
          ]),
        if (visible.isEmpty && _uploads.isEmpty && _loadError == null)
          widget.fixedKind != null && _canAdd
              ? _dropZone(s, t, z)
              : Text(s['photosEmpty'], style: t.bodyMedium?.copyWith(color: z.muted)),
        if (visible.isNotEmpty && !queueOnly)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: PhotoGrid(photos: visible, viewUrl: (p) => widget.api.photoViewUrl(widget.jobId, p.id), onOpen: _view),
          ),
        if (_uploads.isNotEmpty)
          UploadQueue(
            items: [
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
            ],
            done: [
              if (queueOnly)
                for (final p in visible)
                  UploadedRow(
                    thumbnail: PhotoThumb(load: () => widget.api.photoViewUrl(widget.jobId, p.id)),
                    sizeBytes: p.sizeBytes,
                  ),
            ],
            uploaded: visible.length,
            uploadedBytes: visible.fold(0, (a, p) => a + p.sizeBytes),
          ),
        if (showTile)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: PhotoAddTile(max: maxPhotosPerJob, onTap: _chooseSource),
          ),
        if (_canAdd && !showTile && !(queueOnly && uploading)) ...[
          const SizedBox(height: ZSpace.xs),
          if (widget.fixedKind == null) ...[
            SegmentedButton<PhotoKind>(
              key: const Key('photo-kind'),
              showSelectedIcon: false,
              segments: [for (final k in PhotoKind.values) ButtonSegment(value: k, label: Text(s['photoKind_${k.name}']))],
              selected: {_kind},
              onSelectionChanged: (v) => setState(() => _kind = v.first),
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          if (widget.fixedKind != null)
            Row(children: [
              Expanded(child: _tonalButton(const Key('photo-camera'), Icons.photo_camera_outlined, s['photoTakeShort'], () => _add(PhotoSource.camera), z)),
              const SizedBox(width: ZSpace.sm),
              Expanded(child: _tonalButton(const Key('photo-gallery'), Icons.photo_library_outlined, s['photoPickShort'], () => _add(PhotoSource.gallery), z)),
            ])
          else
            Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
              OutlinedButton.icon(key: const Key('photo-camera'), onPressed: () => _add(PhotoSource.camera), icon: const Icon(Icons.photo_camera_outlined), label: Text(s['photoCamera'])),
              OutlinedButton.icon(key: const Key('photo-gallery'), onPressed: () => _add(PhotoSource.gallery), icon: const Icon(Icons.photo_library_outlined), label: Text(s['photoGallery'])),
            ]),
        ],
      ],
    );
  }

  Widget _tonalButton(Key key, IconData icon, String label, VoidCallback onTap, ZangarColors z) => FilledButton.tonalIcon(
        key: key,
        onPressed: onTap,
        icon: Icon(icon, size: 20),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(46),
          backgroundColor: z.primary.withValues(alpha: 0.12),
          foregroundColor: z.primary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );

  Widget _dropZone(Strings s, TextTheme t, ZangarColors z) => Padding(
        padding: const EdgeInsets.only(bottom: ZSpace.sm),
        child: CustomPaint(
        key: const Key('photo-dropzone'),
        painter: DashedBorderPainter(z.primary.withValues(alpha: 0.5)),
        child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Column(children: [
          Icon(Icons.photo_camera_outlined, color: z.primary, size: 34),
          const SizedBox(height: 8),
          Text(s['photoDropTitle'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(s['photoDropBody'], textAlign: TextAlign.center, style: t.bodyMedium?.copyWith(color: z.muted)),
        ]),
        ),
        ),
      );
}

