import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'control_tabs.dart' show pageWindow;
import 'orders_pager.dart';
import 'strings.dart';

/// The V3.1 page footer of the orders list: totals and page size at the left, round previous / next at the right.
class OrderPager31 extends StatelessWidget {
  const OrderPager31({
    super.key,
    required this.total,
    required this.page,
    required this.size,
    required this.onPage,
    required this.onSize,
    this.note,
  });

  final int total;
  final int page;
  final int size;
  final ValueChanged<int> onPage;
  final ValueChanged<int> onSize;

  /// Extra muted text, such as when the list was read.
  final Widget? note;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final pages = orderPageCount(total, size);
    Widget round(String key, String tooltip, ZV31Glyph glyph, VoidCallback? onTap) => IconButton(
      key: Key(key),
      tooltip: tooltip,
      onPressed: onTap,
      style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, minimumSize: const Size(48, 48)),
      icon: ZV31Icon(glyph, size: 20, color: onTap == null ? z.disabledInk : z.ink),
    );
    return LayoutBuilder(
      builder: (context, bounds) => _row(context, round, muted, s, z, pages, bounds.maxWidth >= 900),
    );
  }

  Widget _row(
    BuildContext context,
    Widget Function(String, String, ZV31Glyph, VoidCallback?) round,
    TextStyle muted,
    Strings s,
    ZV31 z,
    int pages,
    bool numbered,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 4,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text('${s['ordTotal']}: $total', key: const Key('orders-total'), style: muted),
              Text('${s['ordPage']} ${page + 1} / $pages', key: const Key('orders-page'), style: muted),
              // Wraps rather than overflows with large text on a narrow phone.
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('${s['ordPerPage']}: ', style: muted),
                  DropdownButton<int>(
                    key: const Key('orders-page-size'),
                    value: size,
                    isDense: true,
                    underline: const SizedBox.shrink(),
                    style: muted,
                    items: [for (final n in orderPageSizes) DropdownMenuItem(value: n, child: Text('$n'))],
                    onChanged: (v) => v == null ? null : onSize(v),
                  ),
                ],
              ),
              ?note,
            ],
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              if (numbered && pages > 1)
                for (final p in pageWindow(page, pages))
                  p == null
                      ? Text('…', style: muted)
                      : TextButton(
                          key: Key('orders-page-$p'),
                          onPressed: p == page ? null : () => onPage(p),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(36, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            foregroundColor: z.inkMuted,
                            disabledForegroundColor: z.onPrimarySoft,
                            disabledBackgroundColor: z.primarySoft,
                          ),
                          child: Text('${p + 1}', style: ZV31Text.label),
                        ),
              round('orders-prev', s['ordPrevPage'], ZV31Glyph.arrowLeft, page > 0 ? () => onPage(page - 1) : null),
              round(
                'orders-next',
                s['ordNextPage'],
                ZV31Glyph.chevronRight,
                page + 1 < pages ? () => onPage(page + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
