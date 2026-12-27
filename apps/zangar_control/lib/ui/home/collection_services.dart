import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../home/home_models.dart';
import '../localization/loc.dart';
import 'home_list_tab.dart';
import 'home_parts.dart';
import 'service_picker.dart';

/// Ordered service list of a collection: add, move and remove.
class CollectionServices extends StatelessWidget {
  const CollectionServices({
    super.key,
    required this.services,
    required this.directory,
    required this.city,
    required this.onChanged,
  });
  final List<CollectionService> services;
  final HomeDirectory directory;

  /// City of the collection; null takes services of every city.
  final String? city;
  final ValueChanged<List<CollectionService>> onChanged;

  Future<void> _add(BuildContext context) async {
    final chosen = {for (final s in services) s.id};
    final picked = await pickService(
      context,
      cities: directory.cities,
      services: [
        for (final s in directory.services)
          if (!chosen.contains(s.id) && (city == null || s.city == city)) s,
      ],
    );
    if (picked == null) return;
    onChanged([...services, CollectionService(id: picked.id, title: picked.title, city: picked.city, active: picked.active)]);
  }

  void _move(int from, int to) {
    final next = List.of(services);
    next.insert(to, next.removeAt(from));
    onChanged(next);
  }

  Widget _row(BuildContext context, Loc l, int i) {
    final s = services[i];
    final z = ZangarColors.of(context);
    final otherCity = city != null && s.city != city;
    Widget button(String key, IconData icon, String tooltip, VoidCallback? onPressed) => IconButton(
      key: Key('$key-${s.id}'),
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
    );
    return Row(
      key: Key('home-col-service-${s.id}'),
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${i + 1}. ${s.title}'),
              Text(cityName(directory.cities, s.city, l.lang), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted)),
              if (otherCity)
                Text(l['hmOtherCity'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.danger))
              else if (!s.active)
                Text(l['hmServiceHidden'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.pending.fg)),
            ],
          ),
        ),
        button('home-col-up', Icons.arrow_upward, l['hmMoveUp'], i > 0 ? () => _move(i, i - 1) : null),
        button('home-col-down', Icons.arrow_downward, l['hmMoveDown'], i < services.length - 1 ? () => _move(i, i + 1) : null),
        button('home-col-remove', Icons.delete_outline, l['hmRemove'], () => onChanged(List.of(services)..removeAt(i))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l['hmServices'], style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: ZSpace.xs),
        if (services.isEmpty) Text(l['hmNoServices'], style: Theme.of(context).textTheme.bodySmall),
        for (var i = 0; i < services.length; i++)
          Padding(padding: const EdgeInsets.only(bottom: ZSpace.xs), child: _row(context, l, i)),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('home-col-add'),
            onPressed: services.length < HomeCollection.maxServices ? () => _add(context) : null,
            icon: const Icon(Icons.add),
            label: Text(l['hmAddService']),
          ),
        ),
      ],
    );
  }
}
