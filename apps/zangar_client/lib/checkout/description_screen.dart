import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import 'checkout_controller.dart';
import 'checkout_widgets.dart';
import 'photo_io.dart';

/// "Описание и фото" of the checkout row in 127:103357: the task in words and up to [maxPhotos] photos.
class CheckoutDescriptionScreen extends StatefulWidget {
  const CheckoutDescriptionScreen({super.key, required this.controller});
  final CheckoutController controller;

  @override
  State<CheckoutDescriptionScreen> createState() => _CheckoutDescriptionScreenState();
}

class _CheckoutDescriptionScreenState extends State<CheckoutDescriptionScreen> {
  CheckoutController get _c => widget.controller;
  late final _text = TextEditingController(text: _c.description);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final problem = _c.detailsProblem;
        return CheckoutPage(
          pageKey: const Key('checkout-description'),
          title: s['coDescriptionRow'],
          bar: CheckoutPriceBar(label: s['coDone'], onPressed: () => Navigator.of(context).pop()),
          children: [
            CheckoutSection(s['coDescription']),
            CheckoutDescription(controller: _text, maxLength: maxDescription, hint: s['coDescriptionHint'], onChanged: _c.setDescription),
            CheckoutSection(s['coPhotos'], hint: s['coOptional']),
            if (_c.photos.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final p in _c.photos) CheckoutPhoto(key: ValueKey('photo-${p.localId}'), photo: p, onRemove: () => _c.removePhoto(p), onRetry: () => _c.retryPhoto(p)),
                ]),
              ),
            if (_c.photos.length < maxPhotos)
              Row(key: const Key('add-photo'), children: [
                Expanded(child: CheckoutPhotoSource(key: const Key('photo-camera'), label: s['coCamera'], onTap: () => _c.addPhoto(PhotoSource.camera))),
                const SizedBox(width: 12),
                Expanded(child: CheckoutPhotoSource(key: const Key('photo-gallery'), label: s['coGallery'], onTap: () => _c.addPhoto(PhotoSource.gallery))),
              ]),
            if (problem == 'coPhotoFailed' || problem == 'coPhotosWait') CheckoutNote(s[problem!]),
          ],
        );
      },
    );
  }
}
