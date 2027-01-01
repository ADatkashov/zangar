import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../catalog/catalog_v31.dart';
import '../people_v31.dart';
import '../section_layout.dart';
import '../strings.dart';

String cityCoord(double? v) => v == null ? '—' : v.toStringAsFixed(4);

PTag _status(BuildContext context, CityAdminRow c) =>
    PTag(tone: c.active ? PTone.success : PTone.neutral, label: catText(context, c.active ? 'active' : 'off'));

/// Desktop (127:246827): the city table with the selected city beside it.
class CityTableView extends StatelessWidget {
  const CityTableView({
    super.key,
    required this.search,
    required this.refresh,
    required this.all,
    required this.visible,
    required this.selected,
    required this.panel,
    required this.onSelect,
  });

  final Widget search;
  final Widget? refresh;
  final List<CityAdminRow> all;
  final List<CityAdminRow> visible;
  final CityAdminRow? selected;
  final Widget? panel;
  final ValueChanged<CityAdminRow> onSelect;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (refresh == null) search else Row(children: [Expanded(child: search), const SizedBox(width: 8), refresh!]),
              const SizedBox(height: 12),
              Expanded(
                child: visible.isEmpty
                    ? SingleChildScrollView(child: ZV31State.empty(key: const Key('geo-empty'), title: s['geoEmpty']))
                    : ListView(
                        key: const Key('geo-scroll'),
                        children: [
                          V31Table(
                            columns: [
                              V31Column(catText(context, 'city'), flex: 1),
                              V31Column(catText(context, 'code'), width: 130),
                              V31Column(catText(context, 'centre'), width: 210),
                              V31Column(catText(context, 'status'), width: 140),
                            ],
                            rows: [
                              for (final c in visible)
                                V31Row(
                                  key: Key('geo-city-${c.slug}'),
                                  selected: c.slug == selected?.slug,
                                  onTap: () => onSelect(c),
                                  cells: [
                                    V31Cell(c.name(s.lang), strong: true, sub: '${c.nameKk} · ${c.nameEn}'),
                                    V31Cell(c.slug),
                                    V31Cell(
                                      c.centerLat != null && c.centerLon != null
                                          ? '${c.centerLat!.toStringAsFixed(3)}, ${c.centerLon!.toStringAsFixed(3)}'
                                          : '—',
                                    ),
                                    _status(context, c),
                                  ],
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${s['ordersShown']}: ${visible.length} · ${catText(context, 'total')}: ${all.length}, '
                            '${catText(context, 'activeCount')}: ${all.where((c) => c.active).length}, '
                            '${catText(context, 'boxed')}: ${all.where((c) => c.hasBox).length}',
                            key: const Key('geo-shown'),
                            style: ZV31Text.caption.copyWith(color: z.inkMuted),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
        if (panel != null) ...[const SizedBox(width: 16), panel!],
      ],
    );
  }
}

/// The selected city without the right to edit it.
class CityFactsPanel extends StatelessWidget {
  const CityFactsPanel({super.key, required this.city});
  final CityAdminRow city;

  @override
  Widget build(BuildContext context) => V31Panel(
    key: const Key('geo-panel'),
    children: [
      Text(city.name(Strings.of(context).lang), style: ZV31Text.subtitle.copyWith(color: ZV31.of(context).ink)),
      PLine(catText(context, 'code'), city.slug),
      PLine(catText(context, 'centreLat'), cityCoord(city.centerLat)),
      PLine(catText(context, 'centreLon'), cityCoord(city.centerLon)),
      PLine(catText(context, 'status'), catText(context, city.active ? 'active' : 'off')),
    ],
  );
}

/// Phone and unframed screens: counts, search and city cards.
class CityCardsView extends StatelessWidget {
  const CityCardsView({super.key, required this.search, required this.all, required this.visible, required this.onRefresh, required this.onOpen});
  final Widget search;
  final List<CityAdminRow> all;
  final List<CityAdminRow> visible;
  final Future<void> Function() onRefresh;
  final ValueChanged<CityAdminRow>? onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        key: const Key('geo-scroll'),
        padding: EdgeInsets.zero,
        children: [
          KpiStrip(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
            children: [
              zKpiTile(context, 'kpi-geo-total', s['geoTotal'], '${all.length}', Icons.place_outlined, z.primary),
              zKpiTile(context, 'kpi-geo-active', s['geoActiveKpi'], '${all.where((c) => c.active).length}', Icons.check_circle_outline, z.successFg),
              zKpiTile(context, 'kpi-geo-box', s['geoWithBox'], '${all.where((c) => c.hasBox).length}', Icons.crop_square_outlined, z.warningFg),
            ],
          ),
          Padding(padding: const EdgeInsets.all(ZSpace.md), child: search),
          if (visible.isEmpty)
            ZV31State.empty(key: const Key('geo-empty'), title: s['geoEmpty'])
          else
            for (final c in visible)
              Padding(
                padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, 8),
                child: PCard(
                  clip: true,
                  padding: EdgeInsets.zero,
                  child: InkWell(
                    key: Key('geo-city-${c.slug}'),
                    onTap: onOpen == null ? null : () => onOpen!(c),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: V31Cell(
                              c.name(s.lang),
                              strong: true,
                              sub: [
                                c.slug,
                                if (c.centerLat != null && c.centerLon != null) '${cityCoord(c.centerLat)}, ${cityCoord(c.centerLon)}',
                                if (!c.hasBox) s['geoNoBox'],
                              ].join(' · '),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(child: _status(context, c)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.sm),
            child: Text('${s['ordersShown']}: ${visible.length}', key: const Key('geo-shown'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ),
        ],
      ),
    );
  }
}

/// The full-page city settings of a phone or an unframed screen.
class CityFormPage extends StatelessWidget {
  const CityFormPage({
    super.key,
    required this.title,
    required this.name,
    required this.names,
    required this.status,
    required this.coordinates,
    required this.error,
    required this.save,
    required this.onCancel,
  });

  final String title;
  final String name;
  final List<Widget> names;
  final Widget status;
  final List<Widget> coordinates;
  final Widget? error;
  final Widget save;
  final VoidCallback? onCancel;

  Widget _card(ZV31 z, String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.md),
    child: PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final general = _card(z, name, names);
    final visibility = _card(z, catText(context, 'status'), [status]);
    final coords = _card(z, s['geoBox'], coordinates);
    final actions = Row(
      children: [
        Expanded(child: OutlinedButton(key: const Key('geo-cancel'), style: outlineButton(context), onPressed: onCancel, child: Text(s['cancel']))),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: save),
      ],
    );
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.all(ZSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(key: const Key('geo-back'), icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).pop(false)),
                    Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.title.copyWith(color: z.ink))),
                  ],
                ),
                const SizedBox(height: ZSpace.sm),
                if (box.maxWidth >= 900)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: Column(children: [general, coords])),
                      const SizedBox(width: ZSpace.md),
                      Expanded(flex: 2, child: visibility),
                    ],
                  )
                else ...[general, visibility, coords],
                if (error != null) Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: error),
                Align(alignment: Alignment.centerRight, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: actions)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
