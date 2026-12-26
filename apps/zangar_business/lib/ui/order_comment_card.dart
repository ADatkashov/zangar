import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';
import 'order_surface.dart';
import 'strings.dart';

/// «Комментарий клиента» card (ref 18): heading plus the note on a lavender plate.
class OrderCommentCard extends StatelessWidget {
  const OrderCommentCard({super.key, required this.note});
  final String note;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return OrderSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.chat_bubble_outline, color: BizColors.brand, size: 20),
              const SizedBox(width: ZSpace.sm),
              Flexible(
                child: Text(
                  s['customerComment'],
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(ZSpace.sm),
            decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : const Color(0xFFEAECFB), borderRadius: BorderRadius.circular(12)),
            child: Text(note, style: t.bodyMedium),
          ),
        ],
      ),
    );
  }
}
