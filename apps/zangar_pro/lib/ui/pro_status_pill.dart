import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';

import 'pro_palette.dart';

/// Pill for a Row sibling of an [Expanded] title: shrinks and wraps to two lines at large text scales.
Widget flexibleStatusPill(JobStatus status, String label) =>
    Flexible(child: ProStatusPill(status: status, label: label, maxLines: 2));

/// Status pill of the references: soft tinted capsule with a status glyph.
class ProStatusPill extends StatelessWidget {
  const ProStatusPill({super.key, required this.status, required this.label, this.big = false, this.maxLines = 1});
  final JobStatus status;
  final String label;
  final bool big;

  /// Lines the label may use before it is ellipsized (1 keeps the capsule slim).
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final z = ZangarColors.of(context);
    final (IconData icon, Color fg, Color bg) = switch (status) {
      JobStatus.assigned => (Icons.circle, z.primary, dark ? ProPalette.tileDark : const Color(0xFFD3F0DE)),
      JobStatus.accepted => (Icons.check, z.primary, dark ? ProPalette.tileDark : const Color(0xFFD3F0DE)),
      JobStatus.enRoute => (
        Icons.directions_car_filled,
        dark ? const Color(0xFF8CC4F5) : const Color(0xFF1B5FA6),
        dark ? const Color(0xFF16304A) : const Color(0xFFDCEBFA),
      ),
      JobStatus.arrived => (
        Icons.location_on,
        dark ? const Color(0xFF8CC4F5) : const Color(0xFF1B5FA6),
        dark ? const Color(0xFF16304A) : const Color(0xFFDCEBFA),
      ),
      JobStatus.inProgress => (
        Icons.play_arrow_rounded,
        dark ? const Color(0xFFB7E37A) : const Color(0xFF2A7019),
        dark ? const Color(0xFF263A14) : const Color(0xFFE2F3CF),
      ),
      JobStatus.completed => (Icons.check, z.ink, dark ? const Color(0xFF2A2D36) : const Color(0xFFEDEBE8)),
      JobStatus.cancelled => (Icons.close, z.danger, dark ? ProPalette.dangerTintDark : ProPalette.dangerTintLight),
    };
    final size = big ? 15.0 : 14.0;
    return Semantics(
      container: true,
      label: label,
      child: ExcludeSemantics(
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: big ? 14 : 12, vertical: 4),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: status == JobStatus.assigned ? 9 : 17, color: fg),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: maxLines,
                  overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
                  style: TextStyle(fontSize: size, fontWeight: FontWeight.w600, color: fg, height: 1.25),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
