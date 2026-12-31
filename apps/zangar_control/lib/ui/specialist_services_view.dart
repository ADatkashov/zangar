import '../admin/access_scope.dart';
import '../admin/access.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../specialists/specialist_requests_api.dart';
import 'admins/admin_parts.dart';
import 'amount_format.dart';
import 'confirm_action.dart';
import 'strings.dart';
import 'localization/wire_strings.dart';
import 'paged_view.dart';
import 'wire_errors.dart';
import '../realtime/live.dart';

/// Services performed by specialists (slot 032): search, status filter, sorting, and linking or unlinking a service
/// (history is kept). Photos, the specialist and category pickers and "add service" are not in the contract and are not drawn.
class SpecialistServicesView extends StatefulWidget {
  const SpecialistServicesView({super.key, required this.api, this.specialistId});
  final SpecialistRequestsApi api;

  /// Narrows the list to one specialist (opened from a profile).
  final String? specialistId;

  @override
  State<SpecialistServicesView> createState() => _SpecialistServicesViewState();
}

class _SpecialistServicesViewState extends State<SpecialistServicesView> {
  String _query = '';
  bool? _active;
  String _sort = 'title';
  bool _desc = false;
  int _version = 0;
  bool _busy = false;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<({int total, List<SpecialistService> items})> _fetch(int offset, int limit) => widget.api.services(
    query: _query,
    specialistId: widget.specialistId,
    active: _active,
    sort: _sort,
    descending: _desc,
    limit: limit,
    offset: offset,
  );

  Future<void> _toggle(SpecialistService s) async {
    if (_busy) return;
    final w = WireStrings.of(context);
    if (s.active &&
        !await confirmAction(context,
            question: Strings.of(context)['spsUnlinkAsk'], detail: '${s.title} · ${s.specialistName}', action: w['spsUnlink'])) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await widget.api.setServiceLink(s.specialistId, s.offerId, active: !s.active);
      if (mounted) setState(() => _version++);
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wireErrorText(context, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _card(SpecialistService s, WireStrings w) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final category = switch (w.lang) {
      'kk' => s.categoryTitleKk ?? s.categoryTitleRu,
      'en' => s.categoryTitleEn ?? s.categoryTitleRu,
      _ => s.categoryTitleRu,
    };
    final symbol = currencySymbol(s.currency);
    return ZCard(
      key: Key('sps-${s.offerId}-${s.specialistId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(s.title, style: t.titleSmall)),
              ZStatusBadge(kind: s.active ? ZStatusKind.success : ZStatusKind.neutral, label: s.active ? w['spsActive'] : w['spsInactive']),
            ],
          ),
          if ((category ?? '').isNotEmpty) Text(category!, style: t.bodySmall?.copyWith(color: z.muted)),
          const SizedBox(height: ZSpace.xs),
          Text(
            '${s.specialistName}${s.specialistVerified ? ' · ${w['spsVerified']}' : ''} · '
            '${s.rating == null ? w['spsNoRating'] : '${s.rating!.toStringAsFixed(1)} (${s.reviews})'}',
            style: t.bodyMedium,
          ),
          Text(
            '${groupAmount(s.priceFrom)} $symbol · ${s.durationMinutes} ${w['spsMin']}',
            style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: ZSpace.sm),
          Wrap(
            children: [
              if (AccessScope.can(context, Perm.catalogWrite))
              OutlinedButton(
                key: Key('sps-toggle-${s.offerId}-${s.specialistId}'),
                style: inlineButton,
                onPressed: _busy ? null : () => _toggle(s),
                child: Text(s.active ? w['spsUnlink'] : w['spsLink']),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = WireStrings.of(context);
    final sorts = {for (final k in ['title', 'specialist', 'price', 'duration', 'rating']) k: w.wire('spsSort', k)};
    return Column(
      key: const Key('sps-body'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: TextField(
            key: const Key('sps-search'),
            maxLength: 120,
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), () => setState(() {
                _query = v.trim();
                _version++;
              }));
            },
            decoration: InputDecoration(hintText: w['spsSearch'], prefixIcon: const Icon(Icons.search), isDense: true, counterText: ''),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.xs),
          child: Row(
            children: [
              FilterDrop(
                key: ValueKey('sps-status-$_active'),
                label: w['spsStatus'],
                allLabel: w['spsAll'],
                value: _active == null ? null : (_active! ? 'active' : 'inactive'),
                values: {'active': w['spsActive'], 'inactive': w['spsInactive']},
                onChanged: (v) => setState(() {
                  _active = v == null ? null : v == 'active';
                  _version++;
                }),
              ),
              const SizedBox(width: ZSpace.xs),
              FilterDrop(
                key: ValueKey('sps-sort-$_sort'),
                label: w['spsSortBy'],
                allLabel: w.wire('spsSort', 'title'),
                value: _sort == 'title' ? null : _sort,
                values: {for (final e in sorts.entries) if (e.key != 'title') e.key: e.value},
                onChanged: (v) => setState(() {
                  _sort = v ?? 'title';
                  _version++;
                }),
              ),
              IconButton(
                key: const Key('sps-desc'),
                tooltip: w['spsDescending'],
                isSelected: _desc,
                onPressed: () => setState(() {
                  _desc = !_desc;
                  _version++;
                }),
                icon: Icon(_desc ? Icons.arrow_downward : Icons.arrow_upward),
              ),
            ],
          ),
        ),
        Expanded(
          child: PagedView<SpecialistService>(
            topics: LiveTopics.specialists,
            key: ValueKey('sps-${widget.specialistId}'),
            version: _version,
            fetch: _fetch,
            emptyText: w['spsEmpty'],
            itemBuilder: (context, s) => _card(s, w),
          ),
        ),
      ],
    );
  }
}
