import 'package:material_ui/material_ui.dart';

/// Square service cover (first gallery image) or a lavender tile with a tool glyph.
class ServiceCover extends StatelessWidget {
  const ServiceCover({super.key, required this.url, required this.size});
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget fallback() => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(16)),
      child: Icon(Icons.handyman_outlined, color: const Color(0xFF7025EF), size: size * .36),
    );
    final u = url;
    if (u == null || u.isEmpty) return fallback();
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.network(u, width: size, height: size, fit: BoxFit.cover, errorBuilder: (context, error, stack) => fallback()),
    );
  }
}
