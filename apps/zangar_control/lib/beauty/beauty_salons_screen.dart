import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_cities.dart';
import 'beauty_kit.dart';
import 'beauty_salon_form.dart';
import 'beauty_salon_screen.dart';
import 'beauty_theme.dart';

/// Salon registry (`GET /control/partners`): name search and the restriction filter the API offers. It has no rating
/// column, export or rating filter.
class BeautySalonsScreen extends StatefulWidget {
  const BeautySalonsScreen({super.key, required this.api, required this.canModerate, required this.canAudit, this.cities});
  final BeautyControlApi api;
  final bool canModerate;
  final bool canAudit;
  final BeautyCities? cities;

  @override
  State<BeautySalonsScreen> createState() => _BeautySalonsScreenState();
}

class _BeautySalonsScreenState extends State<BeautySalonsScreen> {
  final _search = TextEditingController();
  String _query = '';
  bool? _suspended;
  int _version = 0;
  Map<String, String> _cities = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Strings.of(context).lang;
    cityNames(widget.cities, lang).then((names) {
      if (mounted) setState(() => _cities = names);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    final created = await openBeautySalonForm(context, widget.api, widget.cities);
    if (created == true && mounted) setState(() => _version++);
  }

  Future<void> _open(ControlSalon salon) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => BeautyTheme(
        child: BeautySalonScreen(
          api: widget.api,
          salonId: salon.id,
          cities: _cities,
          canModerate: widget.canModerate,
          canAudit: widget.canAudit,
        ),
      ),
    ));
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.canModerate)
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: FilledButton.icon(
              key: const Key('beauty-salon-new'),
              onPressed: _register,
              icon: const Icon(Icons.add),
              label: Text(s['beautyRegister']),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 420,
                child: TextField(
                  key: const Key('beauty-salon-search'),
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: s['beautySalonSearch']),
                  onSubmitted: (v) => setState(() => _query = v.trim()),
                ),
              ),
              for (final (value, id, label) in const [
                (null, 'all', 'filterAll'),
                (false, 'open', 'beautyUnrestricted'),
                (true, 'restricted', 'beautyRestricted'),
              ])
                ChoiceChip(
                  key: Key('beauty-salon-filter-$id'),
                  label: Text(s[label]),
                  selected: _suspended == value,
                  onSelected: (_) => setState(() => _suspended = value),
                ),
            ],
          ),
        ),
        Expanded(
          child: BeautyPaged<ControlSalon>(
            version: (_query, _suspended, _version),
            emptyText: s['beautySalonsEmpty'],
            cards: true,
            fetch: (page, size) => widget.api.salons(query: _query, suspended: _suspended, page: page, size: size),
            row: (context, salon, _) => BeautyItem(
              key: Key('beauty-salon-${salon.id}'),
              icon: Icons.storefront_outlined,
              title: salon.name,
              subtitle: [
                _cities[salon.city] ?? salon.city,
                ?salon.address,
                '${s['beautyMasters']}: ${salon.specialists}',
                '${s['beautyServices']}: ${salon.services}',
              ].join(' · '),
              trailing: salonPill(s, salon),
              onTap: () => _open(salon),
            ),
          ),
        ),
      ],
    );
  }
}

/// Restricted by Control wins over the salon's own "switched off".
BeautyPill salonPill(Strings s, ControlSalon salon) => salon.suspended
    ? BeautyPill(s['beautyRestrictedOne'], ZStatusKind.danger)
    : salon.active
        ? BeautyPill(s['beautyActive'], ZStatusKind.success)
        : BeautyPill(s['beautyOff'], ZStatusKind.neutral);
