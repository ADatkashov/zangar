import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../jobs/photo_io.dart';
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
  const PhotosSection({super.key, required this.jobId, required this.status, required this.api, required this.picker, required this.uploader});
  final String jobId;
  final JobStatus status;
  final JobsApi api;
  final PhotoPicker picker;
  final PhotoUploader uploader;

  @override
  State<PhotosSection> createState() => _PhotosSectionState();
}

class _PhotosSectionState extends State<PhotosSection> {
  List<JobPhoto> _photos = const [];
  final _uploads = <_Upload>[];
  int _nextId = 0;
  late PhotoKind _kind = widget.status == JobStatus.inProgress ? PhotoKind.after : PhotoKind.before;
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
      _kind = widget.status == JobStatus.inProgress ? PhotoKind.after : _kind;
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final l = await widget.api.photos(widget.jobId);
      if (!mounted) return;
      setState(() {
        _photos = l;
        _loadError = null;
      });
    } catch (_) {
      if (mounted) setState(() => _loadError = 'photoLoadFailed');
    }
  }

  Future<void> _add(PhotoSource source) async {
    final s = Strings.of(context);
    PickedPhoto? picked;
    try {
      picked = await widget.picker.pick(source);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['photoPickFailed'])));
      return;
    }
    if (picked == null || !mounted) return;
    if (picked.contentType == 'application/octet-stream') {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['photoBadType'])));
      return;
    }
    if (picked.bytes.length > maxPhotoBytes) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['photoTooBig'])));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s['photoPreview']),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: Image.memory(picked!.bytes, key: const Key('photo-preview'), fit: BoxFit.contain, errorBuilder: (_, _, _) => Text(s['photoBadType'])),
        ),
        actions: [
          TextButton(key: const Key('photo-discard'), onPressed: () => Navigator.pop(ctx, false), child: Text(s['cancel'])),
          FilledButton(key: const Key('photo-send'), onPressed: () => Navigator.pop(ctx, true), child: Text(s['photoSend'])),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final u = _Upload(_nextId++, _kind, picked);
    setState(() => _uploads.add(u));
    await _run(u);
  }

  Future<void> _run(_Upload u) async {
    final id = widget.jobId;
    setState(() {
      u.phase = _Phase.uploading;
      u.errorKey = null;
      u.progress = 0;
    });
    try {
      var r = u.reservation;
      if (r == null || !r.expiresAt.isAfter(DateTime.now())) {
        r = await widget.api.reservePhoto(id, kind: u.kind, contentType: u.photo.contentType, sizeBytes: u.photo.bytes.length);
        u.reservation = r;
      }
      await widget.uploader.put(r.uploadUrl, u.photo.bytes, u.photo.contentType, (p) {
        if (mounted) setState(() => u.progress = p);
      });
      await widget.api.confirmPhoto(id, r.photo.id);
      if (!mounted) return;
      setState(() => _uploads.remove(u));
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
    if (!mounted) return;
    setState(() {
      u.phase = _Phase.failed;
      u.errorKey = key;
    });
  }

  Future<void> _view(JobPhoto p) async {
    final s = Strings.of(context);
    try {
      final url = await widget.api.photoViewUrl(widget.jobId, p.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Image.network(url, key: const Key('photo-view'), fit: BoxFit.contain, errorBuilder: (_, _, _) => Text(s['photoViewFailed'])),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s['close']))],
        ),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['photoViewFailed'])));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final visible = _photos.where((p) => p.status == PhotoStatus.uploaded).toList();
    if (!_canAdd && visible.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          visible.isEmpty
              ? s['photosTitle']
              : '${s['photosTitle']} (${visible.length})',
          style: t.titleMedium,
        ),
        const SizedBox(height: ZSpace.sm),
        if (_canAdd)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: z.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.7),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.photo_camera_outlined,
                      color: z.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _kind == PhotoKind.before
                              ? s['photoHintBeforeTitle']
                              : s['photoHintAfterTitle'],
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: z.ink,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _kind == PhotoKind.before
                              ? s['photoHintBeforeBody']
                              : s['photoHintAfterBody'],
                          style: TextStyle(
                            fontSize: 13.5,
                            color: z.ink,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_loadError != null)
          Row(children: [
            Expanded(child: Text(s[_loadError!], style: t.bodyMedium?.copyWith(color: z.danger))),
            TextButton(key: const Key('photos-reload'), onPressed: _load, child: Text(s['retry'])),
          ]),
        if (visible.isEmpty && _uploads.isEmpty && _loadError == null) Text(s['photosEmpty'], style: t.bodyMedium?.copyWith(color: z.muted)),
        for (final p in visible)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: ZCard(
              key: Key('photo-${p.id}'),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.photo_outlined),
                title: Text(s['photoKind_${p.kind.name}']),
                subtitle: Text('${(p.sizeBytes / 1024).round()} KB'),
                trailing: ZStatusBadge(kind: ZStatusKind.success, label: s['photoUploaded']),
                onTap: () => _view(p),
              ),
            ),
          ),
        for (final u in _uploads)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: ZCard(
              key: Key('upload-${u.id}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(Uint8List.sublistView(u.photo.bytes), width: 56, height: 56, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(width: 56, height: 56)),
                    ),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(child: Text(s['photoKind_${u.kind.name}'], style: t.bodyLarge)),
                  ]),
                  const SizedBox(height: ZSpace.sm),
                  if (u.phase == _Phase.uploading) ...[
                    LinearProgressIndicator(key: Key('upload-progress-${u.id}'), value: u.progress == 0 ? null : u.progress),
                    const SizedBox(height: 4),
                    Text(s['photoUploading'], style: t.bodyMedium?.copyWith(color: z.muted)),
                  ] else ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(s[u.errorKey!], key: Key('upload-error-${u.id}'), style: t.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600)),
                    ),
                    Row(children: [
                      TextButton(key: Key('upload-retry-${u.id}'), onPressed: () => _run(u), child: Text(s['retry'])),
                      TextButton(key: Key('upload-drop-${u.id}'), onPressed: () => setState(() => _uploads.remove(u)), child: Text(s['photoDrop'])),
                    ]),
                  ],
                ],
              ),
            ),
          ),
        if (_canAdd) ...[
          const SizedBox(height: ZSpace.xs),
          SegmentedButton<PhotoKind>(
            key: const Key('photo-kind'),
            showSelectedIcon: false,
            segments: [for (final k in PhotoKind.values) ButtonSegment(value: k, label: Text(s['photoKind_${k.name}']))],
            selected: {_kind},
            onSelectionChanged: (v) => setState(() => _kind = v.first),
          ),
          const SizedBox(height: ZSpace.sm),
          Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
            OutlinedButton.icon(key: const Key('photo-camera'), onPressed: () => _add(PhotoSource.camera), icon: const Icon(Icons.photo_camera_outlined), label: Text(s['photoCamera'])),
            OutlinedButton.icon(key: const Key('photo-gallery'), onPressed: () => _add(PhotoSource.gallery), icon: const Icon(Icons.photo_library_outlined), label: Text(s['photoGallery'])),
          ]),
        ],
      ],
    );
  }
}
