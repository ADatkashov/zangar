import 'package:material_ui/material_ui.dart';

/// Order header row of the completion screens (refs 53-55): an icon tile, the
/// title block and a status pill on the right. On narrow screens (< 340 dp)
/// the pill drops under the title block so the title keeps a readable width
/// instead of wrapping letter by letter.
class ReportOrderHeader extends StatelessWidget {
  const ReportOrderHeader({
    super.key,
    required this.tile,
    required this.title,
    required this.pill,
  });

  final Widget tile;
  final Widget title;
  final Widget pill;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final narrow =
            box.maxWidth < 300 * MediaQuery.textScalerOf(context).scale(1);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            tile,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  if (narrow) ...[const SizedBox(height: 6), pill],
                ],
              ),
            ),
            if (!narrow) ...[const SizedBox(width: 8), Flexible(child: pill)],
          ],
        );
      },
    );
  }
}
