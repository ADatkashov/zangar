import 'package:material_ui/material_ui.dart';

import '../services/services_api.dart';
import 'service_wizard.dart';
import 'service_photos.dart';
import 'service_edit_screen.dart';

/// New services run through the five-step wizard (refs 34-38); an existing service opens the edit form.
class ServiceFormScreen extends StatelessWidget {
  const ServiceFormScreen({
    super.key,
    required this.api,
    this.existing,
    this.initialCategory,
    this.photoPicker,
    this.photoUploader,
  });
  final ServicesApi api;
  final OfferService? existing;
  final String? initialCategory;
  final ServicePhotoPicker? photoPicker;
  final ServicePhotoUploader? photoUploader;

  @override
  Widget build(BuildContext context) => existing == null
      ? ServiceWizardScreen(
          api: api,
          initialCategory: initialCategory,
          photoPicker: photoPicker,
          photoUploader: photoUploader,
        )
      : ServiceEditScreen(
          api: api,
          existing: existing,
          initialCategory: initialCategory,
          photoPicker: photoPicker,
          photoUploader: photoUploader,
        );
}
