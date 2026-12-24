import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_chrome.dart';
import 'strings.dart';
import 'pro_kit.dart';

Widget actionFact(
  BuildContext context,
  IconData icon,
  String label,
  String value, {
  Widget? trailing,
}) {
  final t = Theme.of(context).textTheme;
  final z = ZangarColors.of(context);
  return Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: z.primary, size: 26),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: z.ink,
                  height: 1.25,
                ),
              ),
              Text(value, style: t.bodyLarge),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing],
      ],
    ),
  );
}

Widget actionTile(BuildContext context, IconData icon) {
  final z = ZangarColors.of(context);
  final dark = Theme.of(context).brightness == Brightness.dark;
  return Container(
    width: 56,
    height: 56,
    decoration: BoxDecoration(
      color: ProPalette.tile(dark),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Icon(icon, color: z.primary, size: 30),
  );
}

Widget actionPrimaryButton(
  bool busy,
  VoidCallback confirm,
  BuildContext context,
  Key key,
  IconData icon,
  String label,
) {
  return FilledButton.icon(
    key: key,
    onPressed: busy ? null : confirm,
    icon: Icon(icon, size: 22),
    label: Text(busy ? '…' : label),
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(54),
      backgroundColor: ProKit.ctaOf(context),
      foregroundColor: ProKit.onCtaOf(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: Theme.of(context).textTheme.labelLarge
          ?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
    ),
  );
}

Widget actionCancelButton(
  bool busy,
  BuildContext context,
  Key key,
  String label,
) {
  final z = ZangarColors.of(context);
  return FilledButton(
    key: key,
    onPressed: busy ? null : () => Navigator.pop(context),
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(50),
      backgroundColor: z.skeleton,
      foregroundColor: z.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    child: Text(label),
  );
}

/// Square tinted map button next to the address (ref 30).
class ActionMapButton extends StatelessWidget {
  const ActionMapButton({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(12)),
        child: Icon(Icons.map_outlined, color: z.primary, size: 22),
      ),
    );
  }
}

/// Client line of the confirm cards with the platform-mediated call (refs 30/32).
class ActionClientRow extends StatelessWidget {
  const ActionClientRow({super.key, required this.name, this.onCall});
  final String name;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Icon(Icons.person_outline, color: z.primary, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['customer'], style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: z.ink, height: 1.25)),
                Text(name, style: Theme.of(context).textTheme.bodyLarge),
              ],
            ),
          ),
          if (onCall != null)
            InkWell(
              key: const Key('confirm-call'),
              borderRadius: BorderRadius.circular(14),
              onTap: onCall,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.call_outlined, color: z.primary, size: 24),
              ),
            ),
        ],
      ),
    );
  }
}
