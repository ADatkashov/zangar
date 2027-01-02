import 'package:material_ui/material_ui.dart';

import '../shell/shell_layout.dart';
import 'catalog/catalog_v31.dart';
import 'localization/loc.dart';
import 'section_layout.dart';
import 'strings.dart';

/// The phone catalog (9615:422230): chips, the add button and flat rows. The shell names the section.
class CatalogPhonePage extends StatelessWidget {
  const CatalogPhonePage({super.key, required this.body, required this.cities, required this.citiesLabel, required this.onSegment, required this.onAdd});
  final Widget body;
  final bool cities;
  final String citiesLabel;
  final ValueChanged<int> onSegment;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!ShellTitle.above(context)) SectionHeader(title: s['catTitle'], subtitle: s['catSubtitle']),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
          child: Wrap(
            spacing: 8,
            children: [
              V31Chip(key: const Key('cat-seg-services'), label: s['dirServices'], selected: !cities, onTap: () => onSegment(0)),
              V31Chip(key: const Key('cat-seg-cities'), label: citiesLabel, selected: cities, onTap: () => onSegment(2)),
            ],
          ),
        ),
        if (onAdd != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: FilledButton.icon(
              key: const Key('cat-add-service'),
              style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: Text(Loc.of(context)['seAdd']),
            ),
          ),
        Expanded(child: body),
      ],
    );
  }
}
