import 'package:material_ui/material_ui.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import '../ui/components.dart';
import '../ui/home_services_screen.dart';
import '../ui/requests_tab.dart' show statusLabel;
import '../ui/status_screen.dart';
import '../ui/strings.dart';
import '../ui/theme.dart';
import 'service_card.dart';

void openHomeServices(BuildContext context, {String query = ''}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HomeServicesScreen(initialQuery: query)));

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

  static bool _active(BookingStatus s) => s != BookingStatus.completed && s != BookingStatus.cancelled && s != BookingStatus.declined;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return ListView(
      key: const Key('super-home'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.lg),
      children: [
        Row(children: [
          Icon(Icons.apps_rounded, color: z.primary),
          const SizedBox(width: ZSpace.sm),
          Text('ZANGAR', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 1.5), textScaler: TextScaler.noScaling),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              Icon(Icons.location_on_outlined, size: 18, color: z.primary),
              const SizedBox(width: 4),
              Flexible(child: Text(s['city'], overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
            ]),
          ),
        ]),
        const SizedBox(height: ZSpace.lg),
        Text(s['greeting'], style: t.headlineMedium),
        const SizedBox(height: 2),
        Text(s['superTagline'], style: t.bodyLarge?.copyWith(color: z.muted)),
        const SizedBox(height: ZSpace.md),
        TextField(
          key: const Key('home-search'),
          textInputAction: TextInputAction.search,
          onSubmitted: (v) => openHomeServices(context, query: v),
          decoration: InputDecoration(hintText: s['searchHome'], prefixIcon: const Icon(Icons.search)),
        ),
        const SizedBox(height: ZSpace.lg),
        Text(s['catalogTitle'], style: t.titleLarge),
        const SizedBox(height: ZSpace.sm),
        ServiceCard(
          key: const Key('open-home-services'),
          icon: Icons.home_repair_service,
          title: s['homeServices'],
          body: s['homeServicesBody'],
          onTap: () => openHomeServices(context),
        ),
        const SizedBox(height: 10),
        ServiceCard(icon: Icons.add_circle_outline, title: s['comingSoonTitle'], body: s['comingSoonBody']),
        FutureBuilder<List<BookingRequest>>(
          future: _orders,
          builder: (context, snap) {
            // The orders tab shows loading and errors in full; here an unavailable list simply stays out of the way.
            final active = (snap.data ?? const <BookingRequest>[]).where((r) => _active(r.status)).take(2).toList();
            if (active.isEmpty) return const SizedBox.shrink();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: ZSpace.lg),
              Row(children: [
                Expanded(child: Text(s['activeOrders'], style: t.titleLarge)),
                TextButton(key: const Key('all-orders'), onPressed: widget.onOpenOrders, child: Text(s['allOrders'])),
              ]),
              for (final r in active)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ZCard(
                    key: Key('home-order-${r.id}'),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StatusScreen(request: r))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      StatusChip(status: r.status, label: statusLabel(s, r.status)),
                      const SizedBox(height: ZSpace.sm),
                      Text(r.draft.service.title, style: t.titleMedium),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      ],
    );
  }
}
