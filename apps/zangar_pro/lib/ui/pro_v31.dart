import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// The shared `ZV31*` components read the V3.1 work colours from the theme. The app theme always carries them; a host that
/// does not (a widget pumped under another theme) gets the work set for its brightness.
class ProV31 extends StatelessWidget {
  const ProV31({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.extension<ZV31>() != null) return child;
    final work = theme.brightness == Brightness.dark ? ZV31.workDark : ZV31.workLight;
    return Theme(data: theme.copyWith(extensions: [...theme.extensions.values, work]), child: child);
  }
}

/// `V3/NoticeLine`: an explanation in a soft box with an info mark.
class ProNotice extends StatelessWidget {
  const ProNotice(this.text, {super.key, this.title, this.icon = Icons.info_outline});

  final String? title;
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: z.skeleton, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: z.primary),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title case final title?) Text(title, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                Text(text, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
