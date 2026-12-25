import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'strings.dart';

typedef DisputeThumbnailBuilder = Widget Function(ThreadPhoto photo, {Key? key, double size});

class DisputeThumbnail extends StatelessWidget {
  const DisputeThumbnail({super.key, required this.url, required this.onOpen, required this.size});

  final Future<String> url;
  final VoidCallback onOpen;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget tile(Widget child) => Material(
      color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onOpen,
        child: SizedBox(width: size, height: size, child: child),
      ),
    );
    return tile(
      FutureBuilder<String>(
        future: url,
        builder: (context, snap) {
          final url = snap.data;
          if (url == null) {
            return const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)));
          }
          return Image.network(
            url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) => const Icon(Icons.broken_image_outlined, color: BizColors.brand, size: 28),
          );
        },
      ),
    );
  }
}

class DisputeFiles extends StatelessWidget {
  const DisputeFiles({super.key, required this.photos, required this.thumbnail});

  final List<ThreadPhoto>? photos;
  final DisputeThumbnailBuilder thumbnail;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final photos = this.photos;
    if (photos == null) return const Center(child: CircularProgressIndicator());
    if (photos.isEmpty) {
      return Center(
        child: Text(
          s['disputeNoFiles'],
          key: const Key('dispute-no-files'),
          style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(ZSpace.md),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: ZSpace.sm, mainAxisSpacing: ZSpace.sm),
      itemCount: photos.length,
      itemBuilder: (context, i) => thumbnail(photos[i], size: 110, key: Key('dispute-file-${photos[i].id}')),
    );
  }
}
