import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../specialists/specialist_requests_api.dart';
import 'localization/moderation_v31_loc.dart';
import 'review_v31_parts.dart';

/// `Компания` and `Город` of the specialist queue (Figma 127:246117). A filter with nothing to choose is not drawn.
List<Widget> specialistFilterChips(
  BuildContext context, {
  required Map<String, String> companies,
  required Map<String, String> cities,
  required String? company,
  required String? city,
  required ValueChanged<String?> onCompany,
  required ValueChanged<String?> onCity,
}) {
  final l = ModStrings.of(context);
  return [
    if (companies.isNotEmpty)
      V31MenuChip(key: const Key('spq-company'), label: l['company'], allLabel: l['allCompanies'], values: companies, value: company, onChanged: onCompany),
    if (cities.isNotEmpty) V31MenuChip(key: const Key('spq-city'), label: l['city'], allLabel: l['allCities'], values: cities, value: city, onChanged: onCity),
  ];
}

/// Whether the rows show that the server ignored a filter (an older server ignores unknown parameters). A row's city is
/// the first by name of the company's service cities, so under a city filter it is never missing or later than it.
bool ignoredRequestFilter(List<ConnectionRequest> items, {required String? company, required String? city}) =>
    items.any((r) => (company != null && r.partnerId != company) || (city != null && (r.city == null || r.city!.compareTo(city) > 0)));

class SpecialistFilterIgnored extends StatelessWidget {
  const SpecialistFilterIgnored({super.key});

  @override
  Widget build(BuildContext context) {
    final l = ModStrings.of(context);
    return ZStateView(key: const Key('spq-filter-ignored'), icon: Icons.filter_alt_off_outlined, title: l['filterIgnored'], message: l['filterIgnoredBody']);
  }
}
