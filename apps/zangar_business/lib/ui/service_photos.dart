import 'package:zangar_device/zangar_device.dart';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'service_field.dart';
import 'service_v31.dart';
import 'strings.dart';
import 'v31_work_theme.dart';

/// The gallery contract accepts JPEG, PNG or WebP up to 2 MiB (`ImageSpec`); the server re-checks both.
const maxGalleryPhotoBytes = 2 * 1024 * 1024;

/// JPEG, PNG or WebP by magic bytes, otherwise null.
String? sniffGalleryImageType(Uint8List b) {
  if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (b.length >= 8 &&
      b[0] == 0x89 &&
      b[1] == 0x50 &&
      b[2] == 0x4E &&
      b[3] == 0x47 &&
      b[4] == 0x0D &&
      b[5] == 0x0A &&
      b[6] == 0x1A &&
      b[7] == 0x0A) {
    return 'image/png';
  }
  if (b.length >= 12 &&
      b[0] == 0x52 &&
      b[1] == 0x49 &&
      b[2] == 0x46 &&
      b[3] == 0x46 &&
      b[8] == 0x57 &&
      b[9] == 0x45 &&
      b[10] == 0x42 &&
      b[11] == 0x50) {
    return 'image/webp';
  }
  return null;
}

/// Bytes of a chosen image and the content type derived from the bytes themselves (never from the file name).
class PickedServicePhoto {
  const PickedServicePhoto(this.bytes, this.contentType);
  final Uint8List bytes;
  final String contentType;
}

abstract class ServicePhotoPicker {
  /// Null when the user cancelled.
  Future<PickedServicePhoto?> pick();
}

/// System gallery picker. Images are downscaled so a phone photo fits the limit.
class SystemServicePhotoPicker implements ServicePhotoPicker {
  SystemServicePhotoPicker([String scope = 'new']) : _picker = DevicePicker('service.$scope');
  final DevicePicker _picker;

  @override
  Future<PickedServicePhoto?> pick() async {
    final file = await _picker.pickImage(
      requestFullMetadata: false,
      source: ImageSource.gallery,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 85,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return PickedServicePhoto(
      bytes,
      sniffGalleryImageType(bytes) ?? 'application/octet-stream',
    );
  }
}

abstract class ServicePhotoUploader {
  /// HTTP PUT of the bytes to the presigned URL. No Authorization header: the URL is the credential.
  Future<void> put(String url, Uint8List bytes, String contentType);
}

class HttpServicePhotoUploader implements ServicePhotoUploader {
  HttpServicePhotoUploader({
    http.Client? client,
    this.timeout = const Duration(seconds: 120),
  }) : _client = client ?? http.Client();
  final http.Client _client;
  final Duration timeout;

  @override
  Future<void> put(String url, Uint8List bytes, String contentType) async {
    final request = http.Request('PUT', Uri.parse(url))
      ..headers['Content-Type'] = contentType
      ..bodyBytes = bytes;
    final res = await _client.send(request).timeout(timeout);
    await res.stream.drain<void>();
    if (res.statusCode ~/ 100 != 2) {
      throw StateError('gallery upload failed: ${res.statusCode}');
    }
  }
}

enum _PhotoStatus { selected, uploading, uploaded, failed }

class _SessionPhoto {
  _SessionPhoto(this.photo);
  final PickedServicePhoto photo;
  _PhotoStatus status = _PhotoStatus.selected;

  /// Revision of the server row once uploaded; the existing-gallery grid hides
  /// the matching row so one photo is never shown twice.
  String? uploadedRevision;
}

/// Uploads new photos of an existing service. Photos uploaded earlier load from
/// the partner gallery read side (`GET /partner/services/{id}/gallery`) and can
/// be hidden again from the same section.
class ServicePhotosSection extends StatefulWidget {
  const ServicePhotosSection({
    super.key,
    required this.api,
    required this.serviceId,
    this.picker,
    this.uploader,
  });

  final ServicesApi api;
  final String serviceId;
  final ServicePhotoPicker? picker;
  final ServicePhotoUploader? uploader;

  @override
  State<ServicePhotosSection> createState() => _ServicePhotosSectionState();
}

class _ServicePhotosSectionState extends State<ServicePhotosSection> {
  final _photos = <_SessionPhoto>[];
  late final ServicePhotoPicker _picker =
      widget.picker ?? SystemServicePhotoPicker(widget.serviceId);
  late final ServicePhotoUploader _uploader =
      widget.uploader ?? HttpServicePhotoUploader();
  bool _busy = false;
  String? _error;
  List<GalleryImage> _existing = const [];
  bool _existingLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadGallery();
  }

  Future<void> _loadGallery() async {
    try {
      final rows = await widget.api.gallery(widget.serviceId);
      if (!mounted) return;
      setState(() {
        _existing = rows;
        _existingLoaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _error = Strings.of(context)['svcPhotoFailed']);
    }
  }

  Future<void> _deleteExisting(GalleryImage image) async {
    if (_busy) return;
    final s = Strings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => V31WorkTheme(
        child: Builder(
          builder: (context) {
            final z = ZV31.of(context);
            return AlertDialog(
              title: Text(s['svcGalleryDeleteTitle']),
              content: Text(s['svcGalleryDeleteBody']),
              actionsOverflowDirection: VerticalDirection.down,
              actions: [
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('svc-gallery-delete-confirm'),
                    onPressed: () => Navigator.pop(context, true),
                    style: FilledButton.styleFrom(backgroundColor: z.dangerBg, foregroundColor: z.dangerFg),
                    child: Text(s['svcGalleryDelete']),
                  ),
                ),
                SizedBox(width: double.infinity, child: TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s['cancel']))),
              ],
            );
          },
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.api.deleteGalleryImage(widget.serviceId, image.id);
      if (mounted) {
        setState(() {
          _existing = [for (final row in _existing) if (row.id != image.id) row];
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = s['svcPhotoFailed'];
        });
      }
    }
  }

  bool get _hasPending => _photos.any(
    (p) => p.status == _PhotoStatus.selected || p.status == _PhotoStatus.failed,
  );

  Future<void> _add() async {
    if (_busy) return;
    final s = Strings.of(context);
    PickedServicePhoto? picked;
    try {
      picked = await _picker.pick();
    } catch (_) {
      if (mounted) setState(() => _error = s['svcPhotoFailed']);
      return;
    }
    if (picked == null || !mounted) return;
    final photo = picked;
    final type = sniffGalleryImageType(photo.bytes);
    if (type == null || photo.bytes.length > maxGalleryPhotoBytes) {
      setState(() => _error = s['svcPhotosInvalid']);
      return;
    }
    setState(() {
      _error = null;
      _photos.add(_SessionPhoto(PickedServicePhoto(photo.bytes, type)));
    });
  }

  Future<void> _upload() async {
    if (_busy || !_hasPending) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    for (final item in _photos) {
      if (item.status == _PhotoStatus.uploaded ||
          item.status == _PhotoStatus.uploading) {
        continue;
      }
      setState(() => item.status = _PhotoStatus.uploading);
      try {
        final reserved = await widget.api.requestGalleryUpload(
          widget.serviceId,
          contentType: item.photo.contentType,
          sizeBytes: item.photo.bytes.length,
        );
        await _uploader.put(
          reserved.uploadUrl,
          item.photo.bytes,
          item.photo.contentType,
        );
        await widget.api.confirmGalleryUpload(
          widget.serviceId,
          contentType: item.photo.contentType,
          sizeBytes: item.photo.bytes.length,
          revision: reserved.revision,
        );
        item.uploadedRevision = reserved.revision;
        if (mounted) setState(() => item.status = _PhotoStatus.uploaded);
      } catch (_) {
        if (mounted) {
          setState(() {
            item.status = _PhotoStatus.failed;
            _error = s['svcPhotoFailed'];
          });
        }
      }
    }
    if (mounted) setState(() => _busy = false);
    await _loadGallery();
  }

  void _remove(_SessionPhoto item) {
    if (_busy || item.status == _PhotoStatus.uploaded) return;
    setState(() => _photos.remove(item));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final existing = _existingLoaded ? _visibleExisting() : const <GalleryImage>[];
    return Column(
      key: const Key('svc-photos'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, image) in existing.indexed) _existingTile(s, z, image, main: i == 0),
            for (var i = 0; i < _photos.length; i++) _tile(s, z, i, _photos[i]),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton(key: const Key('svc-photos-add'), onPressed: _busy ? null : _add, child: Text(s['svcPhotosAdd'])),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, key: const Key('svc-photos-error'), style: ZV31Text.captionStrong.copyWith(color: z.dangerFg)),
        ],
        if (_hasPending || _busy) ...[
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('svc-photos-upload'),
            onPressed: _busy || !_hasPending ? null : _upload,
            child: _busy ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s['svcPhotosUpload']),
          ),
        ],
      ],
    );
  }

  List<GalleryImage> _visibleExisting() {
    final sessionRevisions = {for (final p in _photos) if (p.uploadedRevision != null) p.uploadedRevision!};
    return [
      for (final image in _existing)
        if (image.available && !sessionRevisions.contains(image.revision)) image,
    ];
  }

  Widget _existingTile(Strings s, ZV31 z, GalleryImage image, {required bool main}) {
    return SizedBox(
      key: Key('svc-gallery-${image.id}'),
      width: 110,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(z.radiusControl),
            child: image.url == null
                ? Container(
                    width: 110,
                    height: 96,
                    color: z.surfaceAlt,
                    child: Icon(Icons.photo_outlined, color: z.inkMuted),
                  )
                : Image.network(
                    image.url!,
                    width: 110,
                    height: 96,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 110,
                      height: 96,
                      color: z.surfaceAlt,
                      child: Icon(Icons.broken_image_outlined, color: z.inkMuted),
                    ),
                  ),
          ),
          if (main) Positioned(left: 6, bottom: 6, child: MainPhotoBadge(label: s['wizPhotoMain'])),
          Positioned(
            top: 4,
            right: 4,
            child: RemovePhotoButton(key: Key('svc-gallery-delete-${image.id}'), tooltip: s['svcGalleryDelete'], onTap: _busy ? null : () => _deleteExisting(image)),
          ),
        ],
      ),
    );
  }

  Widget _tile(Strings s, ZV31 z, int index, _SessionPhoto item) {
    final (icon, label, color) = switch (item.status) {
      _PhotoStatus.selected => (
        Icons.photo_outlined,
        s['svcPhotosSelected'],
        z.inkMuted,
      ),
      _PhotoStatus.uploading => (
        Icons.upload_outlined,
        s['svcPhotosSelected'],
        z.primary,
      ),
      _PhotoStatus.uploaded => (
        Icons.check_circle_outline,
        s['svcPhotosUploaded'],
        z.successFg,
      ),
      _PhotoStatus.failed => (
        Icons.error_outline,
        s['svcPhotosFailed'],
        z.dangerFg,
      ),
    };
    return SizedBox(
      key: Key('svc-photo-$index'),
      width: 110,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(z.radiusControl),
                child: Image.memory(
                  item.photo.bytes,
                  key: Key('svc-photo-preview-$index'),
                  width: 110,
                  height: 96,
                  fit: BoxFit.cover,
                ),
              ),
              if (item.status != _PhotoStatus.uploaded)
                Positioned(
                  top: 4,
                  right: 4,
                  child: RemovePhotoButton(key: Key('svc-photo-remove-$index'), tooltip: s['svcPhotosRemove'], onTap: _busy ? null : () => _remove(item)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(label, style: TextStyle(color: color)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The photo page of one service (BZ-V3-105).
class ServicePhotosScreen extends StatelessWidget {
  const ServicePhotosScreen({super.key, required this.api, required this.serviceId, this.picker, this.uploader});
  final ServicesApi api;
  final String serviceId;
  final ServicePhotoPicker? picker;
  final ServicePhotoUploader? uploader;

  @override
  Widget build(BuildContext context) => ServicePage(
    title: Strings.of(context)['svcPhotosRow'],
    builder: (context) => ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [ServicePhotosSection(api: api, serviceId: serviceId, picker: picker, uploader: uploader)],
    ),
  );
}
