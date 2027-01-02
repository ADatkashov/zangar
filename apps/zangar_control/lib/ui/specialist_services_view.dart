import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../realtime/live.dart';
import '../specialists/specialist_requests_api.dart';
import 'catalog/catalog_v31.dart';
import 'amount_format.dart';
import 'confirm_action.dart';
import 'localization/wire_strings.dart';
import 'people_v31.dart';
import 'strings.dart';
import 'wire_errors.dart';

/// «Services» of a specialist profile (frame 127:249151): service, category, price, status. A row links or unlinks
/// the service for an operator who may write the catalog.
class SpecialistServicesView extends StatefulWidget {
  const SpecialistServicesView({super.key, required this.api, required this.specialistId});
  final SpecialistRequestsApi api;
  final String specialistId;

  @override
  State<SpecialistServicesView> createState() => _SpecialistServicesViewState();
}

class _SpecialistServicesViewState extends State<SpecialistServicesView> {
  /// One request; a specialist has far fewer services.
  static const _limit = 100;
  List<SpecialistService>? _items;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final page = await widget.api.services(specialistId: widget.specialistId, sort: 'title', limit: _limit, offset: 0);
      if (mounted) {
        setState(() {
          _items = page.items;
          _error = null;
        });
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _toggle(SpecialistService s) async {
    if (_busy) return;
    final w = WireStrings.of(context);
    final confirmed = await confirmAction(
      context,
      question: s.active ? Strings.of(context)['spsUnlinkAsk'] : w['spsLink'],
      detail: '${s.title} · ${s.specialistName}',
      action: w[s.active ? 'spsUnlink' : 'spsLink'],
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.api.setServiceLink(s.specialistId, s.offerId, active: !s.active);
      await _load();
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wireErrorText(context, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.specialists, onRefresh: _load, child: _body(context));

  Widget _body(BuildContext context) {
    final w = WireStrings.of(context);
    final items = _items;
    if (items == null) {
      if (_error == null) return const ZSkeleton(height: 84);
      return ZErrorState(
        key: const Key('sps-error'),
        title: wireErrorText(context, _error!),
        message: wireErrorText(context, _error!),
        retryLabel: w['retry'],
        onRetry: _load,
      );
    }
    if (items.isEmpty) return Text(w['spsEmpty'], key: const Key('sps-empty'));
    final phone = MediaQuery.sizeOf(context).width < 600;
    final write = AccessScope.can(context, Perm.catalogWrite);
    final style = ZV31Text.body.copyWith(color: ZV31.of(context).ink);
    String category(SpecialistService s) =>
        (switch (w.lang) {
          'kk' => s.categoryTitleKk,
          'en' => s.categoryTitleEn,
          _ => null,
        }) ??
        s.categoryTitleRu ??
        '—';
    String price(SpecialistService s) =>
        w['spsFrom'].replaceFirst('{price}', '${groupAmount(s.priceFrom)} ${currencySymbol(s.currency)}');
    return V31Table(
      key: const Key('sps-body'),
      columns: [
        V31Column(w['spsColService'], flex: 4),
        if (!phone) V31Column(w['spsColCategory'], flex: 2),
        V31Column(w['spsColPrice'], flex: phone ? 3 : 2, end: true),
        V31Column(w['spsStatus'], flex: phone ? 4 : 2),
      ],
      rows: [
        for (final s in items)
          V31Row(
            key: Key('sps-${s.offerId}-${s.specialistId}'),
            onTap: write && !_busy ? () => _toggle(s) : null,
            cells: [
              Text(s.title, style: style),
              if (!phone) Text(category(s), style: style),
              Text(price(s), style: style, textAlign: TextAlign.end),
              PTag(tone: s.active ? PTone.success : PTone.neutral, label: w[s.active ? 'spsActive' : 'spsInactive']),
            ],
          ),
      ],
    );
  }
}
