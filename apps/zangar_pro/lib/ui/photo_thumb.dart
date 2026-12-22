import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Square thumbnail of an uploaded job photo (refs 49–52 photo list).
///
/// Loads the short-lived view URL lazily and falls back to a neutral tile
/// with a photo glyph while loading or when the URL/image is unavailable.
class PhotoThumb extends StatelessWidget {
  const PhotoThumb({super.key, required this.load, this.size = 56});

  final Future<String> Function() load;
  final double size;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    Widget tile() => Container(
          width: size,
          height: size,
          color: z.skeleton,
          child: Icon(Icons.photo_outlined, color: z.muted),
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: FutureBuilder<String>(
        future: load(),
        builder: (context, snap) {
          final url = snap.data;
          if (url == null || url.isEmpty) return tile();
          return Image.network(
            url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => tile(),
          );
        },
      ),
    );
  }
}
