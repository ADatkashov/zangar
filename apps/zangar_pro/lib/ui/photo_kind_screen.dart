import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../jobs/photo_io.dart';
import 'photos_section.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// Opens the dedicated photo screen of one kind (refs 46/52): order context,
/// photos of that kind only, photo tips and a [Продолжить] button that stays
/// disabled until at least one photo of the kind is uploaded.
Future<void> openPhotoKindScreen(
  BuildContext context, {
  required Job job,
  required PhotoKind kind,
  required JobsApi api,
  required PhotoPicker picker,
  required PhotoUploader uploader,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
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

  bool get _canAdd =>
      widget.job.status == JobStatus.arrived ||
      widget.job.status == JobStatus.inProgress;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final job = widget.job;
    final title = switch (widget.kind) {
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
          ZCard(
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: ProPalette.tile(
                      Theme.of(context).brightness == Brightness.dark,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.build_outlined, color: z.primary, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.orderNumber == null
                            ? job.serviceTitle
                            : s['orderNumberTitle'].replaceAll(
                                '{n}',
                                job.orderNumber!,
                              ),
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: z.ink,
                          height: 1.25,
                        ),
                      ),
                      if (job.orderNumber != null)
                        Text(
                          job.serviceTitle,
                          style: t.bodyMedium?.copyWith(color: z.muted),
                        ),
                      Text(
                        job.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(color: z.muted),
                      ),
                      Text(
                        formatSlotRange(s.lang, job.slot, job.slotEnd),
                        style: t.bodySmall?.copyWith(color: z.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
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
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            s['photoTipsTitle'],
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: z.ink,
              height: 1.25,
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          for (final (icon, key) in [
            (Icons.center_focus_strong_outlined, 'photoTip1'),
            (Icons.wb_sunny_outlined, 'photoTip2'),
            (Icons.image_outlined, 'photoTip3'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.xs),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: z.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: z.primary, size: 20),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(child: Text(s[key], style: t.bodyMedium)),
                ],
              ),
            ),
        ],
      ),
      bottomNavigationBar: _canAdd
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  key: const Key('photo-kind-continue'),
                  onPressed: _count == 0
                      ? null
                      : () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    backgroundColor: const Color(0xFF028156),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: t.labelLarge?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(s['photoContinue']),
                ),
              ),
            )
          : null,
    );
  }
}
