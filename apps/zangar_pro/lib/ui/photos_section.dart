import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../jobs/photo_io.dart';
import 'pro_chrome.dart';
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

  @override
  State<PhotosSection> createState() => _PhotosSectionState();
}

class _PhotosSectionState extends State<PhotosSection> {
  List<JobPhoto> _photos = const [];
  final _uploads = <_Upload>[];
  int _nextId = 0;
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

  Future<void> _load() async {
    try {
      final l = await widget.api.photos(widget.jobId);
      if (!mounted) return;
      setState(() {
        _photos = l;
        _loadError = null;
      });
      widget.onVisibleCountChanged?.call(
        l.where((p) => p.kind == _kind && p.status == PhotoStatus.uploaded).length,
      );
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
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => _PhotoPreviewScreen(bytes: picked!.bytes, kind: _kind),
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
    final visible = _photos
        .where(
          (p) =>
              p.status == PhotoStatus.uploaded &&
              (widget.fixedKind == null || p.kind == widget.fixedKind),
        )
        .toList();
    if (!_canAdd && visible.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          (widget.fixedKind != null ? s['photosListTitle'] : s['photosTitle']) +
              (visible.isEmpty ? '' : ' (${visible.length})'),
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
        if (visible.isEmpty && _uploads.isEmpty && _loadError == null)
          widget.fixedKind != null && _canAdd
              ? _dropZone(s, t, z)
              : Text(s['photosEmpty'], style: t.bodyMedium?.copyWith(color: z.muted)),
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

  Widget _dropZone(Strings s, TextTheme t, ZangarColors z) => Container(
        key: const Key('photo-dropzone'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        margin: const EdgeInsets.only(bottom: ZSpace.sm),
        decoration: BoxDecoration(
          border: Border.all(color: z.primary.withValues(alpha: 0.4), width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(children: [
          Icon(Icons.photo_camera_outlined, color: z.primary, size: 34),
          const SizedBox(height: 8),
          Text(s['photoDropTitle'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(s['photoDropBody'], textAlign: TextAlign.center, style: t.bodyMedium?.copyWith(color: z.muted)),
        ]),
      );
}

/// Ref 49: full-screen photo preview before uploading - the picked photo with
/// its kind pill, [Удалить] discards it, [Использовать фото] continues to the
/// reserve/upload/confirm flow in the section below. Keys are kept from the
/// previous confirm dialog (photo-preview/photo-send/photo-discard).
class _PhotoPreviewScreen extends StatelessWidget {
  const _PhotoPreviewScreen({required this.bytes, required this.kind});

  final Uint8List bytes;
  final PhotoKind kind;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          s['photoPreviewTitle'],
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(
                      bytes,
                      key: const Key('photo-preview'),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Center(
                        child: Text(
                          s['photoBadType'],
                          style: t.bodyMedium?.copyWith(color: z.danger),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: z.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              s['photoKind_${kind.name}'],
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: ZSpace.md),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    key: const Key('photo-discard'),
                    onPressed: () => Navigator.pop(context, false),
                    icon: const Icon(Icons.delete_outline, size: 20),
                    label: Text(s['photoDelete']),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: ProPalette.tile(dark),
                      foregroundColor: z.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: t.labelLarge?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    key: const Key('photo-send'),
                    onPressed: () => Navigator.pop(context, true),
                    icon: const Icon(Icons.check, size: 20),
                    label: Text(
                      s['photoUse'],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: const Color(0xFF028156),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: t.labelLarge?.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the dedicated photo screen of one kind (refs 46/52): order context,
/// photos of that kind only, photo tips and a [Продолжить] button that stays
/// disabled until at least one photo of the kind is uploaded.
Future<void> openPhotoKindScreen(
  BuildContext context, {
  required Job job,
  required PhotoKind kind,
  required JobsApi api,
  required PhotoPicker picker,
  required PhotoUploader uploader,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    builder: (_) => PhotoKindScreen(
      job: job,
      kind: kind,
      api: api,
      picker: picker,
      uploader: uploader,
    ),
  ),
);

class PhotoKindScreen extends StatefulWidget {
  const PhotoKindScreen({
    super.key,
    required this.job,
    required this.kind,
    required this.api,
    required this.picker,
    required this.uploader,
  });

  final Job job;
  final PhotoKind kind;
  final JobsApi api;
  final PhotoPicker picker;
  final PhotoUploader uploader;

  @override
  State<PhotoKindScreen> createState() => _PhotoKindScreenState();
}

class _PhotoKindScreenState extends State<PhotoKindScreen> {
  int _count = 0;

  bool get _canAdd =>
      widget.job.status == JobStatus.arrived ||
      widget.job.status == JobStatus.inProgress;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final job = widget.job;
    final title = switch (widget.kind) {
      PhotoKind.before => s['photoBeforeScreenTitle'],
      PhotoKind.after => s['photoAfterScreenTitle'],
      PhotoKind.evidence => s['photoKind_evidence'],
    };
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            if (job.orderNumber != null)
              Text(
                s['orderNumberTitle'].replaceAll('{n}', job.orderNumber!),
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZCard(
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: ProPalette.tile(
                      Theme.of(context).brightness == Brightness.dark,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.build_outlined, color: z.primary, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.orderNumber == null
                            ? job.serviceTitle
                            : s['orderNumberTitle'].replaceAll(
                                '{n}',
                                job.orderNumber!,
                              ),
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                          height: 1.25,
                        ),
                      ),
                      if (job.orderNumber != null)
                        Text(
                          job.serviceTitle,
                          style: t.bodyMedium?.copyWith(color: z.muted),
                        ),
                      Text(
                        job.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(color: z.muted),
                      ),
                      Text(
                        formatSlotRange(s.lang, job.slot, job.slotEnd),
                        style: t.bodySmall?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          PhotosSection(
            jobId: job.id,
            status: job.status,
            api: widget.api,
            picker: widget.picker,
            uploader: widget.uploader,
            fixedKind: widget.kind,
            onVisibleCountChanged: (c) {
              if (mounted) setState(() => _count = c);
            },
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            s['photoTipsTitle'],
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: z.ink,
              height: 1.25,
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          for (final (icon, key) in [
            (Icons.center_focus_strong_outlined, 'photoTip1'),
            (Icons.wb_sunny_outlined, 'photoTip2'),
            (Icons.image_outlined, 'photoTip3'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.xs),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: z.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: z.primary, size: 20),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(child: Text(s[key], style: t.bodyMedium)),
                ],
              ),
            ),
        ],
      ),
      bottomNavigationBar: _canAdd
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  key: const Key('photo-kind-continue'),
                  onPressed: _count == 0
                      ? null
                      : () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    backgroundColor: const Color(0xFF028156),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: t.labelLarge?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(s['photoContinue']),
                ),
              ),
            )
          : null,
    );
  }
}
