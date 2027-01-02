import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_kit.dart';

/// Beauty categories, read only: the service lists active categories and has no management endpoints.
class BeautyCategoriesScreen extends StatelessWidget {
  const BeautyCategoriesScreen({super.key, required this.api});
  final BeautyControlApi api;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
          child: Text(s['beautyCategoriesNote'], style: mutedStyle(context)),
        ),
        Expanded(
          child: BeautyLoad<List<Category>>(
            version: s.lang,
            load: () => api.categories(s.lang),
            builder: (context, categories, _) => categories.isEmpty
                ? ZStateView(key: const Key('beauty-empty'), icon: Icons.inbox_outlined, title: s['beautyNothing'])
                : ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      ZCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (final (i, c) in categories.indexed) ...[
                              if (i > 0) const Divider(height: 1),
                              ListTile(key: Key('beauty-category-${c.id}'), title: Text(c.title)),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}
