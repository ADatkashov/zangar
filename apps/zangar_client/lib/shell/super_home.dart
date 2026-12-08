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
import 'shell_header.dart';
import 'service_card.dart';
import 'support_screen.dart';

Future<void> openHomeServices(BuildContext context, {String query = ''}) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HomeServicesScreen(initialQuery: query),
      ),
    );

/// ZANGAR home: the Super App entry. Home Services is the only live service; nothing else is offered as working.
class SuperHome extends StatefulWidget {
  const SuperHome({super.key, required this.onOpenOrders, this.active = true});
  final VoidCallback onOpenOrders;
  final bool active;

  @override
  State<SuperHome> createState() => _SuperHomeState();
}

class _SuperHomeState extends State<SuperHome> {
  Future<List<BookingRequest>>? _orders;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_orders != null) return;
    _orders = _fetchOrders();
  }

  @override
  void didUpdateWidget(SuperHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _orders = _fetchOrders();
  }

  Future<List<BookingRequest>> _fetchOrders() {
    final request = BookingScope.of(context).api.mine();
    request.then<void>((_) {}, onError: (Object _) {});
    return request;
  }

  Future<void> _refreshOrders() async {
    final request = _fetchOrders();
    setState(() {
      _orders = request;
    });
    try {
      await request;
    } catch (_) {
      // The orders tab shows the full error and retry action.
    }
  }

  Future<void> _openCatalog({String query = ''}) async {
    await openHomeServices(context, query: query);
    if (mounted) await _refreshOrders();
  }

  Future<void> _openOrder(BookingRequest order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => StatusScreen(request: order)),
    );
    if (mounted) await _refreshOrders();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final content = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      key: const Key('super-home'),
      padding: const EdgeInsets.fromLTRB(
        ZSpace.md,
        ZSpace.sm,
        ZSpace.md,
        ZSpace.lg,
      ),
      children: [
        const ShellHeader(),
        const SizedBox(height: ZSpace.md),
        TextField(
          key: const Key('home-search'),
          textInputAction: TextInputAction.search,
          onSubmitted: (value) => _openCatalog(query: value),
          decoration: InputDecoration(
            hintText: s['searchHome'],
            prefixIcon: const Icon(Icons.search),
          ),
        ),
        const SizedBox(height: ZSpace.lg),
        Text(s['tabCatalog'], style: t.titleLarge),
        const SizedBox(height: ZSpace.sm),
        ServiceTile(
          key: const Key('open-home-services'),
          icon: Icons.home_repair_service,
          title: s['homeServices'],
          onTap: _openCatalog,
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
                  onPressed: () => _openCatalog(query: last.draft.service.title),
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
                .where((r) => r.status.isActive)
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
                      onTap: () => _openOrder(r),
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
                              onPressed: () => _openOrder(r),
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
    return RefreshIndicator(onRefresh: _refreshOrders, child: content);
  }
}
