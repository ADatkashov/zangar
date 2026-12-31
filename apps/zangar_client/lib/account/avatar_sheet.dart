import 'package:material_ui/material_ui.dart';

import '../checkout/photo_io.dart';
import '../checkout/scope.dart';
import '../shell/user_profile.dart';
import '../ui/strings.dart';
import 'account_scope.dart';
import 'account_widgets.dart';
import 'profile_identity.dart' show ProfileAvatar;

enum _Choice { camera, gallery, remove }

/// Take, choose or remove the profile photo. The photo changes only after the server accepted it; true when a new
/// photo was saved.
Future<bool> showAvatarSheet(BuildContext context, UserProfile profile) async {
  final s = Strings.of(context);
  final api = accountApiOf(context);
  final scope = CheckoutScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final choice = await showModalBottomSheet<_Choice>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      void done(_Choice c) => Navigator.of(context).pop(c);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: AccountCard(children: [
            AccountRow(key: const Key('avatar-camera'), icon: Icons.photo_camera_outlined, label: s['accPhotoCamera'], onTap: () => done(_Choice.camera)),
            AccountRow(key: const Key('avatar-gallery'), icon: Icons.photo_library_outlined, label: s['accPhotoGallery'], onTap: () => done(_Choice.gallery)),
            if (profile.avatarUrl != null) AccountRow(key: const Key('avatar-remove'), icon: Icons.delete_outline_rounded, label: s['accPhotoRemove'], danger: true, onTap: () => done(_Choice.remove)),
          ]),
        ),
      );
    },
  );
  if (choice == null) return false;
  bool fail(String key) {
    messenger.showSnackBar(SnackBar(content: Text(s[key])));
    return false;
  }

  try {
    if (choice == _Choice.remove) {
      await api.removeAvatar();
    } else {
      final photo = await scope.picker.scopedTo('avatar').pick(choice == _Choice.camera ? PhotoSource.camera : PhotoSource.gallery);
      if (photo == null) return false;
      if (sniffImageType(photo.bytes) == null || photo.bytes.length > maxPhotoBytes) return fail('accPhotoTooBig');
      await api.uploadAvatar(photo.bytes, photo.contentType, scope.uploader);
    }
    await profile.reloadDetails();
    return choice != _Choice.remove;
  } on Object {
    return fail('accPhotoFailed');
  }
}

/// The photo on the edit form; a tap opens the same choices as on the profile.
class EditablePhoto extends StatelessWidget {
  const EditablePhoto({super.key, required this.profile, required this.name, required this.size, this.onPick});
  final UserProfile profile;
  final String name;
  final double size;

  /// Replaces the default tap (the sheet), so that the form can say the photo was updated.
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: Strings.of(context)['accPhotoChange'],
        child: GestureDetector(
          key: const Key('edit-profile-photo'),
          onTap: onPick ?? () => showAvatarSheet(context, profile),
          child: ListenableBuilder(listenable: profile, builder: (context, _) => ProfileAvatar(name: name, url: profile.avatarUrl, size: size)),
        ),
      );
}
