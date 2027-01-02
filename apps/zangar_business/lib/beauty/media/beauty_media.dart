import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

import '../../ui/service_photos.dart';
import '../beauty_strings.dart';

/// Picking and uploading salon images; tests inject fakes.
class BeautyMedia {
  const BeautyMedia({this.picker, this.uploader});
  final ServicePhotoPicker? picker;
  final ServicePhotoUploader? uploader;

  /// Lets the user choose a picture and stores it at [target]. True when the server took it; a cancelled choice is
  /// silent and a failure is told to the user.
  Future<bool> addImage(BuildContext context, BeautyApi api, ImageTarget target) async {
    final s = BeautyStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    void tell(String key) => messenger.showSnackBar(SnackBar(content: Text(s[key])));
    try {
      final photo = await (picker ?? SystemServicePhotoPicker('beauty')).pick();
      if (photo == null) return false;
      final type = sniffGalleryImageType(photo.bytes);
      if (type == null || photo.bytes.length > maxGalleryPhotoBytes) {
        tell('photoInvalid');
        return false;
      }
      final ticket = await api.prepareImage(target, type, photo.bytes.length);
      await (uploader ?? HttpServicePhotoUploader()).put(ticket.uploadUrl, photo.bytes, type);
      await api.confirmImage(target, type, photo.bytes.length, ticket.revision);
      return true;
    } on Object {
      // The upload URL is a credential: the error is not logged.
      tell('photoFailed');
      return false;
    }
  }
}
