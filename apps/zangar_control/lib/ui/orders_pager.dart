import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'control_tabs.dart';
import 'strings.dart';

const orderPageSizes = [10, 25, 50];

/// Slice of [all] for the 0-based [page].
List<T> orderPageSlice<T>(List<T> all, int page, int size) {
  final from = (page * size).clamp(0, all.length);
  final to = (from + size).clamp(0, all.length);
  return all.sublist(from, to);
}

int orderPageCount(int total, int size) =>
    total == 0 ? 1 : (total + size - 1) ~/ size;

/// Page footer: rows per page, total, numbered pages and previous/next.
class OrdersPager extends StatelessWidget {
  const OrdersPager({
    super.key,
    required this.total,
    required this.page,
    required this.size,
    required this.onPage,
    required this.onSize,
  });

  final int total;
  final int page;
  final int size;
  final ValueChanged<int> onPage;
  final ValueChanged<int> onSize;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final pages = orderPageCount(total, size);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZSpace.md,
        ZSpace.xs,
        ZSpace.md,
        ZSpace.sm,
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: ZSpace.md,
        runSpacing: ZSpace.xs,
        children: [
          // Wraps rather than overflows with large text on a narrow phone.
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${s['ordPerPage']}: ',
                style: t.bodySmall?.copyWith(color: z.muted),
              ),
              DropdownButton<int>(
                key: const Key('orders-page-size'),
                value: size,
                isDense: true,
                items: [
                  for (final n in orderPageSizes)
                    DropdownMenuItem(value: n, child: Text('$n')),
                ],
                onChanged: (v) => v == null ? null : onSize(v),
              ),
            ],
          ),
          Text(
            '${s['ordTotal']}: $total',
            key: const Key('orders-total'),
            style: t.bodySmall,
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                key: const Key('orders-prev'),
                tooltip: s['ordPrevPage'],
                onPressed: page > 0 ? () => onPage(page - 1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              if (MediaQuery.sizeOf(context).width >= 900 && pages > 1)
                for (final p in pageWindow(page, pages))
                  p == null
                      ? Text('…', style: t.bodySmall)
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: InkWell(
                            key: Key('orders-page-$p'),
                            onTap: p == page ? null : () => onPage(p),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                color: p == page ? controlViolet : null,
                                border: Border.all(color: p == page ? controlViolet : z.outline),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              // Centred without stretching: an alignment on the box would take the whole row.
                              child: Center(
                                widthFactor: 1,
                                heightFactor: 1,
                                child: Text('${p + 1}', style: t.bodySmall?.copyWith(color: p == page ? Colors.white : null)),
                              ),
                            ),
                          ),
                        ),
              const SizedBox(width: 4),
              Text(
                '${s['ordPage']} ${page + 1} / $pages',
                key: const Key('orders-page'),
                style: t.bodySmall,
              ),
              IconButton(
                key: const Key('orders-next'),
                tooltip: s['ordNextPage'],
                onPressed: page + 1 < pages ? () => onPage(page + 1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
