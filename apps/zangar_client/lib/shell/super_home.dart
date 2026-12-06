import 'package:material_ui/material_ui.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import '../ui/components.dart';
import '../ui/home_services_screen.dart';
import '../ui/requests_tab.dart' show statusLabel;
import '../ui/status_screen.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatTime;
import '../ui/theme.dart';
import 'addresses_screen.dart';
import 'notifications_screen.dart';
import 'scope.dart';
import 'service_card.dart';
import 'support_screen.dart';

void openHomeServices(BuildContext context, {String query = ''}) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HomeServicesScreen(initialQuery: query),
      ),
    );

/// ZANGAR home: the Super App entry. Home Services is the only live service; nothing else is offered as working.
class SuperHome extends StatefulWidget {
  const SuperHome({super.key, required this.onOpenOrders});
  final VoidCallback onOpenOrders;

  @override
  State<SuperHome> createState() => _SuperHomeState();
}

class _SuperHomeState extends State<SuperHome> {
  Future<List<BookingRequest>>? _orders;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_orders != null) return;
    final f = BookingScope.of(context).api.mine();
    f.then<void>((_) {}, onError: (Object _) {});
    _orders = f;
  }

  static bool _active(BookingStatus s) =>
      s != BookingStatus.completed &&
      s != BookingStatus.cancelled &&
      s != BookingStatus.declined;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return ListView(
      key: const Key('super-home'),
      padding: const EdgeInsets.fromLTRB(
        ZSpace.md,
        ZSpace.sm,
        ZSpace.md,
        ZSpace.lg,
      ),
      children: [
        Row(
          children: [
            Text(
              'ZANGAR',
              style: t.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: z.primary,
                letterSpacing: 0.5,
              ),
              textScaler: TextScaler.noScaling,
            ),
            const SizedBox(width: ZSpace.md),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ZSpace.md,
                    vertical: ZSpace.sm,
                  ),
                  decoration: BoxDecoration(
                    color: z.skeleton,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 18,
                        color: z.primary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          s['city'],
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ListenableBuilder(
              listenable: ShellScope.of(context).notifications,
              builder: (context, _) {
                final unread = ShellScope.of(context).notifications.unread;
                return IconButton(
                  key: const Key('open-notifications'),
                  tooltip: s['notifications'],
                  constraints: const BoxConstraints(
                    minWidth: ZSpace.minTarget,
                    minHeight: ZSpace.minTarget,
                  ),
                  icon: Badge(
                    isLabelVisible: unread > 0,
                    label: Text('$unread'),
                    child: const Icon(Icons.notifications_none),
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        TextField(
          key: const Key('home-search'),
          textInputAction: TextInputAction.search,
          onSubmitted: (v) => openHomeServices(context, query: v),
          decoration: InputDecoration(
            hintText: s['searchHome'],
            prefixIcon: const Icon(Icons.search),
          ),
        ),
        const SizedBox(height: ZSpace.lg),
        Text(s['tabCatalog'], style: t.titleLarge),
        const SizedBox(height: ZSpace.sm),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ServiceTile(
                  key: const Key('open-home-services'),
                  icon: Icons.home_repair_service,
                  title: s['homeServices'],
                  onTap: () => openHomeServices(context),
                ),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: ServiceTile(
                  icon: Icons.add_circle_outline,
                  title: s['comingSoonTitle'],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.lg),
        Text(s['quickActions'], style: t.titleLarge),
        const SizedBox(height: ZSpace.sm),
        Wrap(
          spacing: ZSpace.sm,
          runSpacing: ZSpace.sm,
          children: [
            FutureBuilder<List<BookingRequest>>(
              future: _orders,
              builder: (context, snap) {
                final last =
                    (snap.data ?? const <BookingRequest>[]).firstOrNull;
                if (last == null) return const SizedBox.shrink();
                return ActionChip(
                  key: const Key('quick-repeat'),
                  avatar: const Icon(Icons.replay, size: 18),
                  label: Text(s['repeatOrder']),
                  onPressed: () => openHomeServices(
                    context,
                    query: last.draft.service.title,
                  ),
                );
              },
            ),
            ActionChip(
              key: const Key('quick-addresses'),
              avatar: const Icon(Icons.location_on_outlined, size: 18),
              label: Text(s['addresses']),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AddressesScreen(),
                ),
              ),
            ),
            ActionChip(
              key: const Key('quick-support'),
              avatar: const Icon(Icons.support_agent_outlined, size: 18),
              label: Text(s['support']),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SupportScreen()),
              ),
            ),
          ],
        ),
        FutureBuilder<List<BookingRequest>>(
          future: _orders,
          builder: (context, snap) {
            // The orders tab shows loading and errors in full; here an unavailable list simply stays out of the way.
            final active = (snap.data ?? const <BookingRequest>[])
                .where((r) => _active(r.status))
                .take(2)
                .toList();
            if (active.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: ZSpace.lg),
                Row(
                  children: [
                    Expanded(
                      child: Text(s['activeOrders'], style: t.titleLarge),
                    ),
                    TextButton(
                      key: const Key('all-orders'),
                      onPressed: widget.onOpenOrders,
                      child: Text(s['allOrders']),
                    ),
                  ],
                ),
                for (final r in active)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ZCard(
                      key: Key('home-order-${r.id}'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => StatusScreen(request: r),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StatusChip(
                            status: r.status,
                            label: statusLabel(s, r.status),
                          ),
                          const SizedBox(height: ZSpace.sm),
                          Text(r.draft.service.title, style: t.titleLarge),
                          const SizedBox(height: 2),
                          Text(
                            '${formatDay(s.lang, r.draft.slot)}, ${formatTime(r.draft.slot)}',
                            style: t.bodyMedium?.copyWith(color: z.muted),
                          ),
                          const SizedBox(height: ZSpace.md),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => StatusScreen(request: r),
                                ),
                              ),
                              child: Text(s['openOrder']),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
