import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'service_v31.dart';
import 'strings.dart';

/// City of a new service, asked only when the company profile names none (BZ-V3-106, 107). The choices
/// are the server's active cities; nothing is preselected and no city is assumed.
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

  Future<void> _pick(List<CityOption> cities) async {
    final s = Strings.of(context);
    var choice = widget.selected?.slug;
    final slug = await showServiceSheet<String>(
      context,
      title: s['svcCitySheetTitle'],
      subtitle: s['svcCitySheetHint'],
      children: (context) => [
        StatefulBuilder(
          builder: (context, redraw) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final c in cities) _option(context, c, c.slug == choice, () => redraw(() => choice = c.slug)),
              const SizedBox(height: 4),
              FilledButton(
                key: const Key('svc-city-done'),
                onPressed: choice == null ? null : () => Navigator.pop(context, choice),
                child: Text(s['svcDone']),
              ),
            ],
          ),
        ),
      ],
    );
    if (slug != null && mounted) widget.onSelected(cities.where((c) => c.slug == slug).firstOrNull);
  }

  Widget _option(BuildContext context, CityOption city, bool selected, VoidCallback onTap) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? z.primarySoft : z.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(z.radiusControl),
            side: BorderSide(color: selected ? z.primary : z.divider),
          ),
          child: InkWell(
            key: Key('svc-city-${city.slug}'),
            borderRadius: BorderRadius.circular(z.radiusControl),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
              child: Row(
                children: [
                  Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? z.primary : z.controlBorder),
                  const SizedBox(width: 12),
                  Expanded(child: Text(city.name, style: ZV31Text.body.copyWith(color: z.ink))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final danger = ZV31Text.caption.copyWith(color: z.dangerFg);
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
      choice = ZV31ListRow(
        key: const Key('svc-city'),
        title: '${s['svcCityLabel']} *',
        subtitle: cities.where((c) => c.slug == widget.selected?.slug).firstOrNull?.name ?? s['svcCityHint'],
        onTap: () => _pick(cities),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        choice,
        if (widget.invalid) Text(s['svcRequired'], style: danger),
        const SizedBox(height: 4),
        Text(s['svcCityWhy'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        const SizedBox(height: 12),
      ],
    );
  }
}
