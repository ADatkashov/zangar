import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import '../ui/theme.dart';
import 'service_card.dart';
import 'super_home.dart';

/// All ZANGAR services. Home Services is the only one that is live.
class CatalogTab extends StatelessWidget {
  const CatalogTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return ListView(
      key: const Key('catalog'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
      children: [
        Text(s['catalogTitle'], style: t.headlineSmall),
        const SizedBox(height: ZSpace.sm),
        ServiceCard(
          key: const Key('catalog-home-services'),
          icon: Icons.home_repair_service,
          title: s['homeServices'],
          body: s['homeServicesBody'],
          onTap: () => openHomeServices(context),
        ),
        const SizedBox(height: 10),
        ServiceCard(icon: Icons.add_circle_outline, title: s['comingSoonTitle'], body: s['comingSoonBody']),
      ],
    );
  }
}
