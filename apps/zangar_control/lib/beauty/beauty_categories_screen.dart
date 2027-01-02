import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/people_table.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_kit.dart';

/// Beauty categories, read only (V3.1 127:248224): the service lists active categories and has no management
/// endpoints.
class BeautyCategoriesScreen extends StatelessWidget {
  const BeautyCategoriesScreen({super.key, required this.api});
  final BeautyControlApi api;

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _content);

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    return BeautyLoad<List<Category>>(
      version: s.lang,
      load: () => api.categories(s.lang),
      builder: (context, categories, _) => categories.isEmpty
          ? ZStateView(key: const Key('beauty-empty'), icon: Icons.inbox_outlined, title: s['beautyNothing'])
          : ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(s['beautyCategoriesNote'], style: ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted)),
                const SizedBox(height: 16),
                PTable(
                  minWidth: 320,
                  columns: [pFlex(s['beautyCategory'], 4), pFlex(s['beautyCode'])],
                  rows: [
                    for (final c in categories)
                      (
                        key: Key('beauty-category-${c.id}'),
                        onTap: null,
                        selected: false,
                        cells: <Widget>[Text(c.title), Text(c.code ?? '—')],
                        narrow: PNarrowRow(title: Text(c.title), lines: [?c.code]),
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}
