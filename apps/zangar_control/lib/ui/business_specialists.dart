import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../disputes/models.dart' show ControlApiException;
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../realtime/live.dart';
import '../shell/control_backends.dart';
import 'localization/people_loc.dart';
import 'paged_view.dart';
import 'people_table.dart';
import 'people_v31.dart';
import 'specialist_history.dart';
import 'specialist_panel.dart';
import 'specialist_profile.dart';
import 'strings.dart';

/// Specialists of all companies inside the Business section (frame 127:246568).
class BusinessSpecialists extends StatefulWidget {
  const BusinessSpecialists({
    super.key,
    required this.partners,
    this.orders,
    this.rowKey = 'biz-specialist',
    this.topics = LiveTopics.business,
    this.header,
    this.leading,
    this.error,
  });
  final PartnersApi partners;
  final ControlOrdersApi? orders;

  final String rowKey;
  final Set<String> topics;

  /// Section controls above the list. Hidden while a full-screen view is open.
  final WidgetBuilder? header;

  /// The business section's switch (127:246568): it shares one row with the filters above the list and the panel,
  /// and the first specialist starts selected.
  final Widget? leading;

  /// Replaces the generic load failure.
  final Widget Function(Object error, VoidCallback retry)? error;

  @override
  State<BusinessSpecialists> createState() => _BusinessSpecialistsState();
}

class _BusinessSpecialistsState extends State<BusinessSpecialists> {
  List<GlobalSpecialist>? _items;
  Object? _error;
  String _company = '';
  String _check = '';
  String? _selected;
  GlobalSpecialist? _historyFor;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final items = await widget.partners.controlSpecialists();
      if (mounted) setState(() => _items = items);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ControlApiException && (e.status == 401 || e.forbidden)) _items = null;
        _error = e;
      });
    }
  }

  Future<void> _refreshLive() => silently(widget.partners.controlSpecialists, (items) {
    if (mounted) setState(() => _items = items);
  });

  void _replace(GlobalSpecialist g) => setState(() {
    _items = [for (final x in _items!) x.id == g.id ? g : x];
  });

  Future<void> _open(GlobalSpecialist g) async {
    final result = await Navigator.of(context).push<SpecialistProfileExit>(
      MaterialPageRoute(
        settings: RouteSettings(name: 'dest:specialist:${g.id}'),
        builder: (_) =>
            SpecialistProfileScreen(api: widget.partners, orders: widget.orders, profileApi: ControlBackends.maybeOf(context)?.specialistProfile, initial: g),
      ),
    );
    if (!mounted) return;
    setState(() {
      _historyFor = result;
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(topics: widget.topics, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final history = _historyFor;
    if (history != null && widget.orders != null) {
      return SpecialistHistory(specialist: history, api: widget.orders!, onBack: () => setState(() => _historyFor = null));
    }
    final all = _items;
    if (all == null) {
      final body = _error == null
          ? const Padding(padding: EdgeInsets.all(24), child: ZSkeleton(height: 160))
          : widget.error?.call(_error!, _load) ?? LoadFailure(error: _error!, onRetry: _load);
      final leading = widget.leading;
      final header = widget.header ?? (leading == null ? null : (_) => Padding(padding: const EdgeInsets.fromLTRB(24, 24, 24, 12), child: leading));
      if (header == null) return body;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header(context),
          Expanded(child: body),
        ],
      );
    }
    return LayoutBuilder(builder: (context, bounds) => _content(context, all, bounds.maxWidth));
  }

  Widget _content(BuildContext context, List<GlobalSpecialist> all, double width) {
    final s = Strings.of(context);
    final p = PeopleStrings.of(context);
    final z = ZV31.of(context);
    final leading = widget.leading;
    final companies = {for (final x in all) x.partnerId: x.partnerName};
    final visible = [
      for (final x in all)
        if ((_company.isEmpty || x.partnerId == _company) &&
            (_check.isEmpty || (_check == 'verified' && x.verified) || (_check == 'unverified' && !x.verified) || (_check == 'restricted' && x.restricted)))
          x,
    ];
    final panel = width >= sidePanelFrom;
    final chosen = panel ? visible.where((x) => x.id == _selected).firstOrNull : null;
    final selected = chosen ?? (panel && leading != null ? visible.firstOrNull : null);
    final side = width >= 860 ? 24.0 : 12.0;
    final filters = Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      children: [
        PFilterChip(
          key: const Key('biz-specialists-company'),
          label: p['company'],
          value: _company,
          neutral: '',
          options: {'': p['all'], ...companies},
          onSelected: (v) => setState(() => _company = v),
        ),
        PFilterChip(
          key: const Key('biz-specialists-check'),
          label: p['check'],
          value: _check,
          neutral: '',
          options: {'': p['all'], 'verified': s['spVerifiedYes'], 'unverified': s['spVerifiedNo'], 'restricted': s['spRestrictedYes']},
          onSelected: (v) => setState(() => _check = v),
        ),
      ],
    );
    final list = ListView(
      key: const Key('biz-specialists'),
      padding: EdgeInsets.fromLTRB(side, 0, selected == null ? side : 0, side),
      children: [
        if (widget.header != null) widget.header!(context),
        if (leading == null) ...[filters, const SizedBox(height: 4)],
        PKpiRow(
          tiles: [
            PKpi(key: const Key('kpi-sp-total'), label: p['total'], value: '${all.length}'),
            PKpi(key: const Key('kpi-sp-linked'), label: s['spLinked'], value: '${all.where((x) => x.linked).length}'),
            PKpi(key: const Key('kpi-sp-verified'), label: s['spVerified'], value: '${all.where((x) => x.verified).length}'),
            PKpi(key: const Key('kpi-sp-unverified'), label: s['spUnverified'], value: '${all.where((x) => !x.verified).length}'),
          ],
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          ZEmptyState(key: const Key('sp-empty'), title: s['spEmpty'])
        else
          PTable(
            minWidth: 720,
            columns: [pFlex(p['colSpecialist'], 3), pFlex(p['colCompany'], 2), pFlex(p['colCity'], 2), pFixed(p['colLink'], 140), pFixed(p['colCheck'], 160)],
            rows: [
              for (final x in visible)
                () {
                  final specialty = x.specialty(s.lang) ?? '';
                  final link = PTag(tone: x.linked ? PTone.success : PTone.neutral, label: x.linked ? s['spLinkedYes'] : s['spLinkedNo']);
                  final check = PTag(
                    tone: x.restricted
                        ? PTone.danger
                        : x.verified
                        ? PTone.success
                        : PTone.warning,
                    label: x.restricted
                        ? s['spRestrictedYes']
                        : x.verified
                        ? s['spVerifiedYes']
                        : s['spVerifiedNo'],
                  );
                  return (
                    key: Key('${widget.rowKey}-${x.id}'),
                    onTap: panel ? () => setState(() => _selected = x.id) : () => _open(x),
                    selected: x.id == selected?.id,
                    cells: <Widget>[
                      PTitleCell(title: Text(x.name), caption: specialty.isEmpty ? null : specialty),
                      Text(x.partnerName),
                      Text(x.city ?? '—'),
                      link,
                      check,
                    ],
                    narrow: PNarrowRow(
                      title: Text(x.name),
                      lines: [if (specialty.isNotEmpty) specialty, x.partnerName],
                      trailing: Wrap(spacing: 8, runSpacing: 4, children: [link, check]),
                    ),
                  );
                }(),
            ],
          ),
        if (panel && selected == null && visible.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(p['selectSpecialist'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ),
      ],
    );
    final body = selected == null
        ? list
        : Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: list),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 24, 24),
                child: SpecialistSidePanel(
                  key: ValueKey(selected.id),
                  api: widget.partners,
                  specialist: selected,
                  onChanged: _replace,
                  onOpen: () => _open(selected),
                  onHistory: widget.orders == null ? null : () => setState(() => _historyFor = selected),
                ),
              ),
            ],
          );
    if (leading == null) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          // The filters end with the list, not over the panel.
          padding: EdgeInsets.fromLTRB(side, 24, selected == null ? side : 400, 12),
          child: Row(
            children: [
              Expanded(child: leading),
              filters,
            ],
          ),
        ),
        Expanded(child: body),
      ],
    );
  }
}
