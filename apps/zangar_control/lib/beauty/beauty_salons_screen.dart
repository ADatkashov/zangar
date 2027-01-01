import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/people_table.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_cities.dart';
import 'beauty_kit.dart';
import 'beauty_labels.dart';
import 'beauty_salon_form.dart';
import 'beauty_salon_panel.dart';
import 'beauty_salon_screen.dart';
import 'beauty_theme.dart';

/// Salon registry (`GET /control/partners`), V3.1 127:247763: search, the status filter, the table and, on a wide
/// screen, the selected salon beside it. The API filters by name and restriction only, so there is no city filter.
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
  static const _pageSize = 20;
  final _search = TextEditingController();
  String _query = '';
  String _status = 'all';
  int _page = 0;
  int _version = 0;
  String? _selected;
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

  void _filter(VoidCallback change) => setState(() {
        change();
        _page = 0;
        _selected = null;
      });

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
  Widget build(BuildContext context) => PeopleTheme(builder: _content);

  Widget _content(BuildContext context) => LayoutBuilder(
        builder: (context, bounds) {
          final split = bounds.maxWidth >= sidePanelFrom && MediaQuery.textScalerOf(context).scale(16) <= 20;
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _toolbar(context, bounds.maxWidth - 48),
                const SizedBox(height: 16),
                Expanded(
                  child: BeautyLoad<BeautyPageOf<ControlSalon>>(
                    version: (_query, _status, _page, _version),
                    load: () => widget.api.salons(
                      query: _query,
                      suspended: switch (_status) { 'open' => false, 'restricted' => true, _ => null },
                      page: _page,
                      size: _pageSize,
                    ),
                    builder: (context, data, _) => _list(context, data, split),
                  ),
                ),
              ],
            ),
          );
        },
      );

  Widget _toolbar(BuildContext context, double width) {
    final s = Strings.of(context);
    final narrow = width < 700;
    final search = PSearch(
      key: const Key('beauty-salon-search'),
      controller: _search,
      hint: s['beautySalonSearch'],
      onChanged: (v) {
        if (v.trim() != _query) _filter(() => _query = v.trim());
      },
    );
    final status = PFilterChip(
      key: const Key('beauty-salon-status'),
      label: s['beautyColStatus'],
      value: _status,
      neutral: 'all',
      options: {'all': s['filterAll'], 'open': s['beautyUnrestricted'], 'restricted': s['beautyRestricted']},
      onSelected: (v) => _filter(() => _status = v),
    );
    final add = widget.canModerate
        ? FilledButton.icon(
            key: const Key('beauty-salon-new'),
            style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(64, 48))),
            onPressed: _register,
            icon: const Icon(Icons.add),
            label: Text(s['beautyRegister']),
          )
        : null;
    if (narrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          search,
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: status),
          if (add != null) ...[const SizedBox(height: 8), add],
        ],
      );
    }
    return Row(
      children: [
        SizedBox(width: 320, child: search),
        const SizedBox(width: 8),
        status,
        const Spacer(),
        ?add,
      ],
    );
  }

  Widget _list(BuildContext context, BeautyPageOf<ControlSalon> data, bool split) {
    final s = Strings.of(context);
    if (data.total == 0) {
      return ZStateView(key: const Key('beauty-empty'), icon: Icons.inbox_outlined, title: s['beautySalonsEmpty']);
    }
    final selected = data.items.where((x) => x.id == _selected).firstOrNull ?? data.items.firstOrNull;
    final list = ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [_table(context, data.items, split ? selected?.id : null, split), _pager(context, data)],
    );
    if (!split || selected == null) return list;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: list),
        const SizedBox(width: 16),
        Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: BeautySalonPanel(
            key: ValueKey(selected.id),
            api: widget.api,
            salon: selected,
            city: _cities[selected.city] ?? selected.city,
            canModerate: widget.canModerate,
            onOpen: () => _open(selected),
            onChanged: () => setState(() => _version++),
          ),
        ),
      ],
    );
  }

  Widget _table(BuildContext context, List<ControlSalon> items, String? selectedId, bool split) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return PTable(
      minWidth: 640,
      columns: [
        pFlex(s['beautySalon'], 3),
        pFlex(s['beautyCity'], 2),
        pFlex(s['beautyMasters'], 1),
        pFlex(s['beautyServices'], 1),
        pFixed(s['beautyColStatus'], 140),
      ],
      rows: [
        for (final salon in items)
          () {
            final city = _cities[salon.city] ?? salon.city;
            final tag = salonTag(s, salon);
            return (
              key: Key('beauty-salon-${salon.id}'),
              onTap: split ? () => setState(() => _selected = salon.id) : () => _open(salon),
              selected: salon.id == selectedId,
              cells: <Widget>[
                PTitleCell(title: Text(salon.name), caption: salon.address),
                Text(city),
                Text('${salon.specialists}'),
                Text('${salon.services}'),
                tag,
              ],
              narrow: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(salon.name, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                  Text(
                    [
                      city,
                      ?salon.address,
                      '${s['beautyMasters']}: ${salon.specialists}',
                      '${s['beautyServices']}: ${salon.services}',
                    ].join(' · '),
                    style: ZV31Text.caption.copyWith(color: z.inkMuted),
                  ),
                  const SizedBox(height: 6),
                  tag,
                ],
              ),
            );
          }(),
      ],
    );
  }

  Widget _pager(BuildContext context, BeautyPageOf<ControlSalon> data) {
    final s = Strings.of(context);
    final from = _page * _pageSize + 1;
    return Row(
      children: [
        Expanded(
          child: Text(
            '$from–${from + data.items.length - 1} ${s['beautyOf']} ${data.total}',
            key: const Key('beauty-range'),
            style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
          ),
        ),
        IconButton(
          key: const Key('beauty-prev'),
          tooltip: s['beautyPrev'],
          icon: const Icon(Icons.chevron_left),
          onPressed: _page == 0
              ? null
              : () => setState(() {
                    _page--;
                    _selected = null;
                  }),
        ),
        IconButton(
          key: const Key('beauty-next'),
          tooltip: s['beautyNext'],
          icon: const Icon(Icons.chevron_right),
          onPressed: data.hasNext
              ? () => setState(() {
                    _page++;
                    _selected = null;
                  })
              : null,
        ),
      ],
    );
  }
}
