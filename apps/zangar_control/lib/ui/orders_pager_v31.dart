import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'localization/wire_strings.dart';
import 'orders_pager.dart';
import 'strings.dart';

/// The page footer of frame 127:246210: the shown range with the server order, round previous / next at the right.
class OrderPager31 extends StatelessWidget {
  const OrderPager31({
    super.key,
    required this.total,
    required this.page,
    required this.size,
    required this.onPage,
  });

  final int total;
  final int page;
  final int size;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final z = ZV31.of(context);
    final pages = orderPageCount(total, size);
    // The phone frame draws no footer; it is kept only when there is another page to reach.
    if (pages <= 1 && MediaQuery.sizeOf(context).width < 600) return const SizedBox.shrink();
    final first = total == 0 ? 0 : page * size + 1;
    final last = (page + 1) * size < total ? (page + 1) * size : total;
    Widget round(String key, String tooltip, ZV31Glyph glyph, VoidCallback? onTap) => IconButton(
      key: Key(key),
      tooltip: tooltip,
      onPressed: onTap,
      style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, minimumSize: const Size(48, 48)),
      icon: ZV31Icon(glyph, size: 20, color: onTap == null ? z.disabledInk : z.ink),
    );
    return Padding(
      // The wide list is already inset; the narrow one runs to the screen edges.
      padding: EdgeInsets.symmetric(horizontal: MediaQuery.sizeOf(context).width < 880 ? 16 : 0, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$first–$last / $total · ${w['ordNewestFirst']}',
              key: const Key('orders-total'),
              style: ZV31Text.caption.copyWith(color: z.inkMuted),
            ),
          ),
          round('orders-prev', s['ordPrevPage'], ZV31Glyph.arrowLeft, page > 0 ? () => onPage(page - 1) : null),
          const SizedBox(width: 8),
          round(
            'orders-next',
            s['ordNextPage'],
            ZV31Glyph.chevronRight,
            page + 1 < pages ? () => onPage(page + 1) : null,
          ),
        ],
      ),
    );
  }
}
