import 'package:material_ui/material_ui.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../jobs/photo_io.dart';
import 'photos_section.dart';
import 'pro_navigation.dart';
import 'pro_unsaved_guard.dart';
import 'pro_v31.dart';
import 'strings.dart';

/// Opens the photos of a job; [kind] only matters for the optional evidence group, which it shows at once.
Future<void> openPhotoKindScreen(
  BuildContext context, {
  required Job job,
  required PhotoKind kind,
  required JobsApi api,
  required PhotoPicker picker,
  required PhotoUploader uploader,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    builder: (_) => PhotoKindScreen(job: job, kind: kind, api: api, picker: picker, uploader: uploader),
  ),
);

/// V3.1 «Фото до и после»: the specialist's photos of both stages on one screen, «Готово» at the foot.
class PhotoKindScreen extends StatefulWidget {
  const PhotoKindScreen({super.key, required this.job, required this.kind, required this.api, required this.picker, required this.uploader});

  final Job job;
  final PhotoKind kind;
  final JobsApi api;
  final PhotoPicker picker;
  final PhotoUploader uploader;

  @override
  State<PhotoKindScreen> createState() => _PhotoKindScreenState();
}

class _PhotoKindScreenState extends State<PhotoKindScreen> {
  final _sections = {for (final kind in PhotoKind.values) kind: GlobalKey<PhotosSectionState>()};
  final _pending = ValueNotifier<Map<PhotoKind, int>>(const {});

  @override
  void dispose() {
    _pending.dispose();
    super.dispose();
  }

  Widget _section(PhotoKind kind) => KeyedSubtree(
    key: Key('photos-${kind.name}'),
    child: PhotosSection(
      key: _sections[kind],
      jobId: widget.job.id,
      status: widget.job.status,
      api: widget.api,
      picker: widget.picker,
      uploader: widget.uploader,
      fixedKind: kind,
      guarded: false,
      optional: kind == PhotoKind.evidence && widget.kind != PhotoKind.evidence,
      onPendingChanged: (n) {
        if (mounted) _pending.value = {..._pending.value, kind: n};
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ProV31(
      child: ProUnsavedGuard(
        listenable: _pending,
        isDirty: () => _pending.value.values.any((n) => n > 0),
        onDiscard: () {
          for (final section in _sections.values) {
            section.currentState?.dropAll();
          }
        },
        child: Scaffold(
          appBar: proSubAppBar(context, s['todayPhotosRow'], centered: true),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            children: [
              _section(PhotoKind.before),
              const SizedBox(height: 20),
              _section(PhotoKind.after),
              const SizedBox(height: 12),
              _section(PhotoKind.evidence),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Builder(
                builder: (context) => FilledButton(
                  key: const Key('photo-kind-continue'),
                  // maybePop, so photos still on their way are asked about.
                  onPressed: () => Navigator.maybePop(context),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  child: Text(s['photoDone']),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
