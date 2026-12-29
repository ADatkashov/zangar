import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_colors.dart';
import 'strings.dart';

/// Blocks of the Design V2 Business dashboard.

/// Service id to its catalog category title, for services that have a known category.
Map<String, String> serviceCategoryTitles(List<OfferService> services, List<ServiceCategory> categories, String lang) {
  final titles = {for (final c in categories) c.id: c.title(lang)};
  return {for (final s in services) if (titles[s.categoryId] != null) s.id: titles[s.categoryId]!};
}

/// «ZANGAR Business», date and city, the notification bell with its unread dot and the profile button.
class DashboardHeader extends StatelessWidget {
  const DashboardHeader({super.key, required this.subtitle, required this.unread, required this.onNotifications, required this.onProfile});
  final String subtitle;
  final bool unread;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final soft = IconButton.styleFrom(
      backgroundColor: z.primaryContainer,
      foregroundColor: z.primary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
    );
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(TextSpan(children: [
              TextSpan(text: 'ZANGAR ', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w900, letterSpacing: 1.5, color: z.ink)),
              TextSpan(text: 'Business', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: z.primary)),
            ])),
          ),
          Text(subtitle, style: t.bodySmall?.copyWith(color: z.muted)),
        ]),
      ),
      Badge(
        isLabelVisible: unread,
        smallSize: 10,
        child: IconButton(
          key: const Key('tab-notifications'),
          style: soft,
          tooltip: s['notificationsTitle'],
          onPressed: onNotifications,
          icon: const Icon(Icons.notifications_none),
        ),
      ),
      const SizedBox(width: ZSpace.sm),
      IconButton(key: const Key('open-profile'), style: soft, tooltip: s['account'], onPressed: onProfile, icon: const Icon(Icons.person_outline)),
    ]);
  }
}

/// The violet business hero: company name, count of active orders and the way to the queue.
class DashboardHero extends StatelessWidget {
  const DashboardHero({super.key, required this.company, required this.status, required this.active, required this.onCompany, required this.onOrders});
  final String company;
  final String? status;
  final int active;
  final VoidCallback onCompany;
  final VoidCallback onOrders;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final white = Colors.white.withValues(alpha: .8);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [BizColors.violetDeep, BizColors.brand, BizColors.violetSoft],
            ),
          ),
          child: InkWell(
            key: const Key('hero-company'),
            onTap: onCompany,
            child: Padding(
              padding: const EdgeInsets.all(ZSpace.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(s['v2YourBusiness'], style: t.bodySmall?.copyWith(color: white))),
                  const Icon(Icons.handyman_outlined, color: Colors.white),
                ]),
                const SizedBox(height: ZSpace.xs),
                Text(company, style: t.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                if (status != null) Text(status!, style: t.bodySmall?.copyWith(color: white)),
                const SizedBox(height: ZSpace.md),
                Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(text: '$active ', style: t.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                    TextSpan(text: s['v2Active'], style: t.bodyMedium?.copyWith(color: white)),
                  ])),
                  FilledButton(
                    key: const Key('hero-orders'),
                    style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: BizColors.brand, minimumSize: const Size(0, 40)),
                    onPressed: onOrders,
                    child: Text('${s['v2ToOrders']} →'),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// One tile of the «Сегодня» grid.
class DashboardMetric extends StatelessWidget {
  const DashboardMetric({super.key, required this.label, required this.value, required this.hint, required this.icon});
  final String label;
  final String value;
  final String hint;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Container(
      padding: const EdgeInsets.all(ZSpace.sm + 2),
      decoration: BoxDecoration(color: z.card, borderRadius: BorderRadius.circular(17), border: Border.all(color: z.outline)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: t.bodySmall?.copyWith(color: z.muted))),
          Icon(icon, size: 18, color: z.primary),
        ]),
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
        Text(hint, style: t.bodySmall?.copyWith(color: z.muted)),
      ]),
    );
  }
}

/// Section heading with an optional trailing action.
class DashboardSection extends StatelessWidget {
  const DashboardSection(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: ZSpace.lg, bottom: ZSpace.sm),
    child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
      if (action != null) TextButton(onPressed: onAction, child: Text('$action ›')),
    ]),
  );
}
