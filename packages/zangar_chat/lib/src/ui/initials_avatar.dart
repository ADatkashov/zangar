import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Initials of a person; the chat has no photos.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, required this.name, this.size = 40});

  final String name;
  final double size;

  static String initials(String name) {
    final words = name.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2);
    return [for (final w in words) String.fromCharCode(w.runes.first).toUpperCase()].join();
  }

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final letters = initials(name);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: z.primaryContainer, shape: BoxShape.circle),
        child: letters.isEmpty
            ? Icon(Icons.person_outline, size: size * 0.55, color: z.onPrimaryContainer)
            : Text(
                letters,
                textScaler: TextScaler.noScaling,
                style: TextStyle(fontSize: size * 0.36, fontWeight: FontWeight.w700, color: z.onPrimaryContainer),
              ),
      ),
    );
  }
}
