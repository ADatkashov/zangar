import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// "1–20 of 28" under a V3.1 table, with previous and next once there is more than one page.
class BeautyPager<T> extends StatelessWidget {
  const BeautyPager({super.key, required this.data, required this.page, required this.pageSize, required this.onPage});
  final BeautyPageOf<T> data;
  final int page;
  final int pageSize;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final from = page * pageSize + 1;
    return Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              '$from–${from + data.items.length - 1} ${s['beautyOf']} ${data.total}',
              key: const Key('beauty-range'),
              style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
            ),
          ),
        ),
        if (page > 0 || data.hasNext) ...[
          IconButton(
            key: const Key('beauty-prev'),
            tooltip: s['beautyPrev'],
            icon: const Icon(Icons.chevron_left),
            onPressed: page == 0 ? null : () => onPage(page - 1),
          ),
          IconButton(
            key: const Key('beauty-next'),
            tooltip: s['beautyNext'],
            icon: const Icon(Icons.chevron_right),
            onPressed: data.hasNext ? () => onPage(page + 1) : null,
          ),
        ],
      ],
    );
  }
}
