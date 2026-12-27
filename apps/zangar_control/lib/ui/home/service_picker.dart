import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../localization/loc.dart';
import '../marketing/marketing_format.dart' show tenge;
import 'home_parts.dart';

/// Searchable list of catalog services; completes with the chosen one.
Future<CatalogService?> pickService(
  BuildContext context, {
  required List<CatalogService> services,
  required List<CityAdminRow> cities,
}) => showDialog<CatalogService>(
  context: context,
  builder: (_) => _ServicePicker(services: services, cities: cities),
);

class _ServicePicker extends StatefulWidget {
  const _ServicePicker({required this.services, required this.cities});
  final List<CatalogService> services;
  final List<CityAdminRow> cities;

  @override
  State<_ServicePicker> createState() => _ServicePickerState();
}

class _ServicePickerState extends State<_ServicePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final q = _query.trim().toLowerCase();
    final found = [
      for (final s in widget.services)
        if (q.isEmpty || '${s.title} ${s.partnerName}'.toLowerCase().contains(q)) s,
    ];
    return AlertDialog(
      title: Text(l['hmPickService']),
      insetPadding: const EdgeInsets.all(ZSpace.md),
      content: SizedBox(
        width: 480,
        height: 420,
        child: Column(
          children: [
            TextField(
              key: const Key('home-picker-search'),
              decoration: InputDecoration(hintText: l['hmSearchService'], prefixIcon: const Icon(Icons.search), isDense: true),
              onChanged: (v) => setState(() => _query = v),
            ),
            Expanded(
              child: found.isEmpty
                  ? Center(child: Text(l['hmNoMatches']))
                  : ListView.builder(
                      itemCount: found.length,
                      itemBuilder: (context, i) {
                        final s = found[i];
                        return ListTile(
                          key: Key('home-pick-${s.id}'),
                          contentPadding: EdgeInsets.zero,
                          title: Text(s.title),
                          subtitle: Text(
                            [
                              s.partnerName,
                              cityName(widget.cities, s.city, l.lang),
                              '${l['priceFromPrefix']} ${tenge(s.priceFrom)}',
                              if (!s.active) l['hmServiceHidden'],
                            ].join(' · '),
                          ),
                          onTap: () => Navigator.of(context).pop(s),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l['hmClose']))],
    );
  }
}
