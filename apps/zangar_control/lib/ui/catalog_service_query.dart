import 'package:material_ui/material_ui.dart';

import '../catalog/catalog_api.dart';
import 'csv.dart';
import 'export_csv.dart' if (dart.library.js_interop) 'export_csv_web.dart';
import 'localization/loc.dart';

/// The services list filters; [cityName] and [categoryTitle] let the search match what the row shows.
bool catalogServiceMatches(
  CatalogService c, {
  required String status,
  required String categoryId,
  required String city,
  required String company,
  required String query,
  required String cityName,
  required String? categoryTitle,
}) {
  if (status == 'active' && !c.active) return false;
  if (status == 'hidden' && c.active) return false;
  if (categoryId.isNotEmpty && c.categoryId != categoryId) return false;
  if (city.isNotEmpty && c.city != city) return false;
  if (company.isNotEmpty && c.partnerName != company) return false;
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return '${c.title} ${c.partnerName} ${c.city} $cityName ${categoryTitle ?? ''}'.toLowerCase().contains(q);
}

/// The services as CSV: a download on web, the clipboard elsewhere (no file saver is bundled).
Future<void> exportServicesCsv(BuildContext context, List<CatalogService> services, {required String? Function(String? id) categoryTitle}) async {
  final s = Loc.of(context);
  final rows = [
    csvLine(['id', 'title', 'partner', 'city', 'category', 'priceFromTenge', 'published', 'createdAt']),
    for (final c in services)
      csvLine([c.id, c.title, c.partnerName, c.city, categoryTitle(c.categoryId), c.priceFrom, c.active, c.createdAt?.toIso8601String()]),
  ];
  await exportCsv(rows.join('\r\n'), filename: 'zangar-control-services.csv');
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['gapExported'])));
}
