import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Square thumbnail of an uploaded job photo (refs 49–52 photo list).
///
/// Loads the short-lived view URL lazily and falls back to a neutral tile
/// with a photo glyph while loading or when the URL/image is unavailable.
class PhotoThumb extends StatelessWidget {
  const PhotoThumb({super.key, required this.load, this.size = 56, this.height, this.radius = 8});

  /// Image source for a view URL; tests/captures swap it for an in-memory image.
  @visibleForTesting
  static ImageProvider Function(String url) provider = NetworkImage.new;

  /// The image behind a view URL, for screens that show it larger.
  static ImageProvider image(String url) => provider(url);

  final Future<String> Function() load;
  final double size;

  /// Tile height; defaults to [size] (square).
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    Widget tile() => Container(
          width: size,
          height: height ?? size,
          color: z.skeleton,
          child: Icon(Icons.photo_outlined, color: z.muted),
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: FutureBuilder<String>(
        future: load(),
        builder: (context, snap) {
          final url = snap.data;
          if (url == null || url.isEmpty) return tile();
          return Image(
            image: provider(url),
            width: size,
            height: height ?? size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => tile(),
          );
        },
      ),
    );
  }
}
