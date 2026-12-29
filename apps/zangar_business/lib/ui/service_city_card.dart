import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'service_field.dart';
import 'service_wizard_layout.dart';
import 'strings.dart';

/// City of a new service, asked only when the company profile names none. The choices are the
/// server's active cities; nothing is preselected and no city is assumed.
class ServiceCityCard extends StatefulWidget {
  const ServiceCityCard({super.key, required this.api, required this.selected, required this.onSelected, required this.invalid});
  final ServicesApi api;
  final CityOption? selected;
  final ValueChanged<CityOption?> onSelected;
  final bool invalid;

  @override
  State<ServiceCityCard> createState() => _ServiceCityCardState();
}

class _ServiceCityCardState extends State<ServiceCityCard> {
  List<CityOption>? _cities;
  bool _failed = false;
  String? _lang;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Strings.of(context).lang;
    if (lang != _lang) {
      _lang = lang;
      _load();
    }
  }

  Future<void> _load() async {
    final lang = _lang!;
    setState(() {
      _cities = null;
      _failed = false;
    });
    try {
      final cities = await widget.api.cities(lang);
      if (mounted && lang == _lang) setState(() => _cities = cities);
    } catch (_) {
      if (mounted && lang == _lang) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final danger = TextStyle(color: z.danger);
    final cities = _cities;
    final Widget choice;
    if (_failed) {
      choice = Column(
        key: const Key('svc-city-error'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['svcCityLoadFailed'], style: danger),
          TextButton(key: const Key('svc-city-retry'), onPressed: _load, child: Text(s['retry'])),
        ],
      );
    } else if (cities == null) {
      choice = const LinearProgressIndicator(key: Key('svc-city-loading'));
    } else if (cities.isEmpty) {
      choice = Text(s['svcCityEmpty'], key: const Key('svc-city-empty'), style: danger);
    } else {
      choice = DropdownButtonFormField<String>(
        key: const Key('svc-city'),
        initialValue: cities.any((c) => c.slug == widget.selected?.slug) ? widget.selected!.slug : null,
        isExpanded: true,
        hint: Text(s['svcCityHint']),
        decoration: InputDecoration(errorText: widget.invalid ? s['svcRequired'] : null),
        items: [for (final c in cities) DropdownMenuItem(value: c.slug, child: Text(c.name))],
        onChanged: (slug) => widget.onSelected(cities.where((c) => c.slug == slug).firstOrNull),
      );
    }
    return wizardCard(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LabeledField(label: s['companyCity'], isRequired: true, child: choice),
          const SizedBox(height: ZSpace.xs),
          Text(s['svcCityWhy'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted)),
        ],
      ),
    );
  }
}
