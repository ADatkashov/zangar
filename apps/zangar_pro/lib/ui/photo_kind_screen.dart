import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../jobs/photo_io.dart';
import 'photo_order_card.dart';
import 'photo_tips.dart';
import 'photos_section.dart';
import 'strings.dart';
import 'pro_palette.dart';

/// Opens the dedicated photo screen of one kind (refs 46/52): order context,
/// photos of that kind only, photo tips and a [Продолжить] button that stays
/// disabled until at least one photo of the kind is uploaded.
/// Resolves to true when the master asked to go on to the final report (ref 52).
Future<bool?> openPhotoKindScreen(
  BuildContext context, {
  required Job job,
  required PhotoKind kind,
  required JobsApi api,
  required PhotoPicker picker,
  required PhotoUploader uploader,
}) => Navigator.of(context).push<bool>(
  MaterialPageRoute<bool>(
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
  bool _queue = false;

  /// Keeps the section (and its uploads) alive while the blocks around it change.
  final _section = GlobalKey();

  bool get _canAdd =>
      widget.job.status == JobStatus.arrived ||
      widget.job.status == JobStatus.inProgress;

  /// After-work photos of a job in progress lead to the final report.
  bool get _toReport =>
      widget.kind == PhotoKind.after && widget.job.status == JobStatus.inProgress;

  /// Refs 50/52 frame the photo list in a card; the queue stands on the page itself.
  Widget _photoCard(Widget section) {
    final framed = !_queue && _count > 0;
    final z = ZangarColors.of(context);
    return Padding(
      key: _section,
      padding: EdgeInsets.zero,
      child: DecoratedBox(
        decoration: framed
            ? BoxDecoration(
                color: z.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: z.outline.withValues(alpha: 0.5)),
              )
            : const BoxDecoration(),
        child: Padding(
          padding: EdgeInsets.all(framed ? 12 : 0),
          child: section,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final job = widget.job;
    final title = _queue ? s['photoUploadScreenTitle'] : switch (widget.kind) {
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
          if (!_queue) PhotoOrderCard(job: job),
          const SizedBox(height: ZSpace.md),
          _photoCard(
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
              onQueueChanged: (q) {
                if (mounted) setState(() => _queue = q);
              },
            ),
          ),
          if (!_queue && _count == 0) const PhotoTips(),
        ],
      ),
      bottomNavigationBar: _canAdd && !_queue
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  key: const Key('photo-kind-continue'),
                  onPressed: _count == 0
                      ? null
                      : () => Navigator.of(context).pop(_toReport),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    backgroundColor: ProPalette.action,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: t.labelLarge?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: _toReport
                      ? Row(
                          children: [
                            const Icon(Icons.description_outlined),
                            Expanded(
                              child: Text(s['photoToReport'], textAlign: TextAlign.center),
                            ),
                            const Icon(Icons.arrow_forward),
                          ],
                        )
                      : Text(s['photoContinue']),
                ),
              ),
            )
          : null,
    );
  }
}
