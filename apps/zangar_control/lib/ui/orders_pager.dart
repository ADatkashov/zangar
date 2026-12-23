import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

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

/// Page footer: rows per page, total and previous/next. Paging is done on the fetched list because the control
/// list endpoint has no server pagination.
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
          Row(
            mainAxisSize: MainAxisSize.min,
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
