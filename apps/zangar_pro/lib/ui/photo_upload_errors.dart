import '../jobs/models.dart';
import '../jobs/photo_io.dart';

/// Text key for a photo upload the server refused.
String refusedUploadKey(JobsApiException e) {
  if (e.storageUnavailable) return 'photoStorageOff';
  if (e.photoLimit) return 'photoLimit';
  return e.invalidState ? 'photoStageOver' : 'photoUploadFailed';
}

/// Text key for bytes that did not reach the storage.
String transferUploadKey(PhotoUploadException e) => e.status == 0 ? 'photoOffline' : 'photoUploadFailed';
