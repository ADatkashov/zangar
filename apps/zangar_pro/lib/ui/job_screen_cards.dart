import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'job_photo_row.dart';

/// Refs 46/52: photo evidence opens per-kind dedicated screens (capturing and
/// uploading there); this card shows the counts and thumbnails like ref 33.
class JobPhotosCard extends StatelessWidget {
  const JobPhotosCard({super.key, required this.photos, required this.onOpen, required this.thumbnail});
  final List<JobPhoto> photos;
  final ValueChanged<PhotoKind> onOpen;
  final Future<String?> Function(String) thumbnail;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return ZCard(
      key: const Key('job-photos-entry'),
      child: Column(
        children: [
          for (var i = 0; i < PhotoKind.values.length; i++) ...[
            if (i > 0) Divider(color: z.outline.withValues(alpha: 0.5)),
            JobPhotoRow(photos: photos, kind: PhotoKind.values[i], onOpen: onOpen, thumbnail: thumbnail),
          ],
        ],
      ),
    );
  }
}
