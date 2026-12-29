import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'media/beauty_media.dart';
import 'media/gallery_screen.dart';
import 'service_form.dart';

/// Create or edit one service. The partner list carries Russian texts only, so the KK and EN ones are read from the
/// catalog; a hidden service is not there and the form says that saving empty fields clears them.
class ServiceEditor extends StatefulWidget {
  const ServiceEditor({super.key, required this.api, this.service, this.media = const BeautyMedia()});
  final BeautyApi api;
  final BeautyMedia media;
  final SalonService? service;

  @override
  State<ServiceEditor> createState() => _ServiceEditorState();
}

class _ServiceEditorState extends State<ServiceEditor> {
  Future<ServiceDraft> _load(String lang) async {
    final service = widget.service;
    final categories = widget.api.categories(lang);
    final draft = ServiceDraft(await categories, service);
    if (service == null) return draft;
    try {
      final kk = await widget.api.catalogService(service.id, 'kk');
      final en = await widget.api.catalogService(service.id, 'en');
      // The catalog falls back to Russian: an identical text is no translation.
      String other(String? value, String? russian) => value == null || value == russian ? '' : value;
      draft.titleKk.text = other(kk.title, service.title);
      draft.titleEn.text = other(en.title, service.title);
      draft.descriptionKk.text = other(kk.description, service.description);
      draft.descriptionEn.text = other(en.description, service.description);
    } on BeautyException catch (e) {
      if (e.code != 'service_not_found') rethrow;
      draft.translationsUnknown = true;
    }
    return draft;
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return Scaffold(
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        BeautyHeader(title: s['service'], onBack: () => Navigator.of(context).maybePop()),
        Expanded(
          child: BeautyLoad<ServiceDraft>(
            load: () => _load(s.lang),
            refreshable: false,
            builder: (context, draft, _) => ServiceForm(
              draft: draft,
              // Photos belong to a saved service; a new one gets the row after the first save.
              photos: widget.service == null
                  ? null
                  : BeautyRows(children: [
                      BeautyRow(
                        key: const Key('service-photos'),
                        icon: Icons.image_outlined,
                        title: s['photos'],
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => GalleryScreen(api: widget.api, service: widget.service!, media: widget.media))),
                      ),
                    ]),
              save: (body) async {
                final ok = await beautyRun(context, () => widget.api.saveService(widget.service?.id, body));
                if (ok && context.mounted) Navigator.of(context).pop(true);
              },
            ),
          ),
        ),
        const SizedBox(height: ZSpace.xs),
      ]),
    );
  }
}
