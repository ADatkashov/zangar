import 'package:zangar_device/zangar_device.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

/// Where a photo comes from.
enum PhotoSource { camera, gallery }

/// Bytes of a chosen image and the content type derived from the bytes themselves (never from the file name).
class PickedPhoto {
  const PickedPhoto(this.bytes, this.contentType);
  final Uint8List bytes;
  final String contentType;
}

/// What the server accepts: JPEG, PNG or WebP up to 10 MiB (the server re-checks both).
const maxPhotoBytes = 10 * 1024 * 1024;

/// Server-side cap of photos per job (WorkPhotoService.MAX_PHOTOS_PER_JOB), all kinds together.
const maxPhotosPerJob = 20;

/// JPEG, PNG or WebP by magic bytes, otherwise null.
String? sniffImageType(Uint8List b) {
  if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) return 'image/jpeg';
  if (b.length >= 8 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47 && b[4] == 0x0D && b[5] == 0x0A && b[6] == 0x1A && b[7] == 0x0A) {
    return 'image/png';
  }
  if (b.length >= 12 && b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 && b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50) {
    return 'image/webp';
  }
  return null;
}

abstract class PhotoPicker {
  /// Null when the user cancelled.
  Future<PickedPhoto?> pick(PhotoSource source);
}

/// A picker whose gallery can hand over several images at once.
abstract class MultiPhotoPicker implements PhotoPicker {
  /// Up to [limit] (at least 2) images; empty when the user cancelled. Some platforms ignore the limit.
  Future<List<PickedPhoto>> pickMany(int limit);
}

/// Camera and gallery through the system pickers. Images are downscaled so a phone photo fits the 10 MiB limit.
class SystemPhotoPicker implements MultiPhotoPicker {
  SystemPhotoPicker([String jobId = '']) : _picker = DevicePicker('job.$jobId');
  final DevicePicker _picker;

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async {
    final file = await _picker.pickImage(
      requestFullMetadata: false,
      source: source == PhotoSource.camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 85,
    );
    return file == null ? null : _read(file);
  }

  @override
  Future<List<PickedPhoto>> pickMany(int limit) async {
    final files = await _picker.pickMultiImage(requestFullMetadata: false, maxWidth: 2048, maxHeight: 2048, imageQuality: 85, limit: limit);
    return [for (final file in files) await _read(file)];
  }

  Future<PickedPhoto> _read(XFile file) async {
    final bytes = await file.readAsBytes();
    return PickedPhoto(bytes, sniffImageType(bytes) ?? 'application/octet-stream');
  }
}

class PhotoUploadException implements Exception {
  const PhotoUploadException(this.status);
  final int status; // 0 = no connection
  @override
  String toString() => 'PhotoUploadException($status)';
}

abstract class PhotoUploader {
  /// HTTP PUT of the bytes to the presigned URL. No Authorization header: the URL is the credential. [onProgress] gets 0..1.
  Future<void> put(String url, Uint8List bytes, String contentType, void Function(double) onProgress);
}

class HttpPhotoUploader implements PhotoUploader {
  HttpPhotoUploader({http.Client? client, this.timeout = const Duration(seconds: 120)}) : _client = client ?? http.Client();
  final http.Client _client;
  final Duration timeout;

  @override
  Future<void> put(String url, Uint8List bytes, String contentType, void Function(double) onProgress) async {
    final request = http.StreamedRequest('PUT', Uri.parse(url))
      ..headers['Content-Type'] = contentType
      ..contentLength = bytes.length;
    const chunk = 32 * 1024;
    unawaited(() async {
      for (var i = 0; i < bytes.length; i += chunk) {
        final end = i + chunk < bytes.length ? i + chunk : bytes.length;
        request.sink.add(Uint8List.sublistView(bytes, i, end));
        onProgress(end / bytes.length);
        await Future<void>.delayed(Duration.zero); // let the framework paint the progress
      }
      await request.sink.close();
    }());
    try {
      final res = await _client.send(request).timeout(timeout);
      await res.stream.drain<void>();
      if (res.statusCode ~/ 100 != 2) throw PhotoUploadException(res.statusCode);
    } on PhotoUploadException {
      rethrow;
    } catch (_) {
      throw const PhotoUploadException(0);
    }
  }
}
