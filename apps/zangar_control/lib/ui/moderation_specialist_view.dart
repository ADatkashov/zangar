import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../partners/partners_api.dart';
import '../realtime/live.dart';
import '../shell/control_backends.dart';
import '../specialists/specialist_requests_api.dart';
import 'company_card_screen.dart';
import 'localization/moderation_v31_loc.dart';
import 'localization/phone_queue_loc.dart';
import 'localization/wire_strings.dart';
import 'moderation_queue_states.dart';
import 'moderation_specialist_record.dart';
import 'moderation_specialist_filters.dart';
import 'phone_queue.dart';
import 'review_pager.dart';
import 'review_v31_parts.dart';

/// Specialist connection requests (frame 127:246117), server-paged; the phone list can also be searched.
class SpecialistModerationView extends StatefulWidget {
  const SpecialistModerationView({super.key, required this.api, required this.tabs, this.partners});
  final SpecialistRequestsApi api;

  /// Gives the company panel of the wide queue its figures and the way to the company; without it only the name is shown.
  final PartnersApi? partners;
  final List<Widget> tabs;

  @override
  State<SpecialistModerationView> createState() => _SpecialistModerationViewState();
}

class _SpecialistModerationViewState extends State<SpecialistModerationView> {
  static const _size = 20;
  RequestStatus _status = RequestStatus.newRequest;
  String _query = '';
  int _offset = 0;
  int _generation = 0;
  ConnectionRequestPage? _page;
  Object? _error;
  String? _selected;
  Timer? _debounce;

  /// The phone list (Figma 127:252000): `pending` (new and in review), `all` or one status.
  String _view = 'pending';
  bool? _phone;

  /// Company and city filters.
  String? _partner;
  String? _city;

  /// City slug to name; stays empty, and the filter hidden, when the list cannot be read.
  Map<String, String> _cities = const {};
  String? _citiesLang;

  /// Most pending requests of one status the phone list holds.
  static const _pendingCap = 100;

  /// Companies by id; stays empty when the list cannot be read, and the panel then keeps the name alone.
  Map<String, Partner> _companies = const {};

  @override
  void initState() {
    super.initState();
    _loadCompanies();
  }

  Future<void> _loadCompanies() async {
    final partners = widget.partners;
    if (partners == null) return;
    await silently(partners.partners, (items) {
      if (mounted) setState(() => _companies = {for (final p in items) p.id: p});
    });
  }

  Future<void> _loadCities(String lang) async {
    final catalog = ControlBackends.maybeOf(context)?.catalog;
    if (catalog == null || lang == _citiesLang) return;
    _citiesLang = lang;
    await silently(() => catalog.cities(lang), (items) {
      if (mounted) setState(() => _cities = {for (final c in items) c.slug: c.name});
    });
  }

  List<Widget> _filters([VoidCallback? chosen]) => specialistFilterChips(
    context,
    companies: {for (final p in _companies.values) p.id: p.tradeName ?? p.name},
    cities: _cities,
    company: _partner,
    city: _city,
    onCompany: (v) {
      _show(() {
        _partner = v;
        _offset = 0;
      });
      chosen?.call();
    },
    onCity: (v) {
      _show(() {
        _city = v;
        _offset = 0;
      });
      chosen?.call();
    },
  );

  Widget _company(BuildContext context, ConnectionRequest r) {
    final l = ModStrings.of(context);
    final company = _companies[r.partnerId];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        V31Heading(l['company']),
        V31Line(l['name'], r.partnerName),
        if (company != null) ...[
          V31Line(l['specialists'], '${company.specialistsCount}'),
          V31Line(l['services'], '${company.servicesCount}'),
          V31Line(l['orders'], '${company.ordersCount}'),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('spq-open-company'),
              style: v31Button(context),
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => CompanyCardScreen(partner: company, partners: widget.partners!),
                ),
              ),
              icon: const Icon(Icons.arrow_forward, size: 20),
              label: Text(l['openCompany']),
            ),
          ),
        ],
      ],
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadCities(Localizations.localeOf(context).languageCode);
    final phone = phoneQueue(context);
    if (phone == _phone) return;
    _phone = phone;
    _offset = 0;
    _page = null;
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<ConnectionRequestPage> _read() async {
    if (_phone != true) {
      return widget.api.requests(status: _status, query: _query, partnerId: _partner, city: _city, limit: _size, offset: _offset);
    }
    if (_view != 'pending') {
      final status = _view == 'all' ? null : RequestStatus.parse(_view);
      return widget.api.requests(status: status, query: _query, partnerId: _partner, city: _city, limit: _size, offset: _offset);
    }
    // The server takes one status at a time: waiting means new or in review, oldest first.
    final pages = await Future.wait([
      for (final s in [RequestStatus.newRequest, RequestStatus.inReview])
        widget.api.requests(status: s, query: _query, partnerId: _partner, city: _city, limit: _pendingCap),
    ]);
    final items = [for (final p in pages) ...p.items]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return (total: pages[0].total + pages[1].total, counts: pages[0].counts, items: items);
  }

  Future<void> _load() async {
    final generation = ++_generation;
    try {
      final page = await _read();
      if (!mounted || generation != _generation) return;
      if (page.items.isEmpty && _offset > 0) {
        _offset = 0;
        return await _load();
      }
      setState(() {
        _page = page;
        _error = null;
      });
    } on Object catch (e) {
      if (mounted && generation == _generation) setState(() => _error = e);
    }
  }

  /// A change of filter or page starts from the spinner.
  void _show(VoidCallback change) {
    setState(() {
      change();
      _page = null;
      _error = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(topics: LiveTopics.business, onRefresh: _load, child: _screen(context));

  /// `Ждут решения · N` and `Все`; the search and the single statuses sit in the sheet.
  Widget _phoneChips(BuildContext context, RequestCounts? counts, Map<RequestStatus, String> statuses) {
    final waiting = counts == null ? null : counts.created + counts.inReview;
    final single = _view == 'pending' || _view == 'all' ? null : statuses[RequestStatus.parse(_view)];
    return QueueChips(
      end: [
        QueueMoreChip(
          active: _query.isNotEmpty || _partner != null || _city != null,
          onTap: () => showQueueSheet(
            context,
            (sheet, rebuild) => [
              _searchField(),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: V31MenuChip(
                  key: const Key('spq-status'),
                  label: ModStrings.of(sheet)['status'],
                  values: {for (final e in statuses.entries) e.key.wire: e.value},
                  value: single == null ? null : _view,
                  onChanged: (v) {
                    if (v == null) return;
                    _showView(v);
                    Navigator.of(sheet).pop();
                  },
                ),
              ),
              Wrap(spacing: 8, children: _filters(() => Navigator.of(sheet).pop())),
            ],
          ),
        ),
      ],
      children: [
        QueueChip(
          key: const Key('spq-pending'),
          label: waiting == null ? pq(context, 'waiting') : ModStrings.of(context).count('waiting', waiting),
          selected: _view == 'pending',
          onTap: () => _showView('pending'),
        ),
        QueueChip(key: const Key('spq-all'), label: pq(context, 'all'), selected: _view == 'all', onTap: () => _showView('all')),
        if (single != null) QueueChip(label: single, selected: true, onTap: () => _showView('pending'), onClear: () => _showView('pending')),
      ],
    );
  }

  void _showView(String view) => _show(() {
    _view = view;
    _offset = 0;
  });

  Widget _searchField() => TextFormField(
    key: const Key('spq-search'),
    initialValue: _query,
    maxLength: 120,
    onChanged: (v) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 350), () {
        if (!mounted) return;
        _show(() {
          _query = v.trim();
          _offset = 0;
        });
      });
    },
    decoration: InputDecoration(hintText: WireStrings.of(context)['spqSearch'], prefixIcon: const Icon(Icons.search, size: 18), isDense: true, counterText: ''),
  );

  /// Company and city, the age, the name and what is asked for; the status is named when it is not a new request.
  Widget _phoneRow(ConnectionRequest r, bool _, VoidCallback onTap) {
    final w = WireStrings.of(context);
    final specialty = r.specialty(w.lang) ?? '';
    final city = r.city ?? '';
    return QueueRow(
      key: Key('spq-${r.id}'),
      over: [r.partnerName, if (city.isNotEmpty) '${city[0].toUpperCase()}${city.substring(1)}'].join(' · '),
      tag: v31Age(context, r.createdAt),
      tone: QueueTagTone.primary,
      title: r.name,
      under: [
        if (specialty.isNotEmpty) specialty,
        if (r.status == RequestStatus.newRequest) pq(context, 'requestLine') else w.wire('spqSt', r.status.wire),
      ].join(' · '),
      onTap: onTap,
    );
  }

  Widget _screen(BuildContext context) {
    final l = ModStrings.of(context);
    final w = WireStrings.of(context);
    final page = _page;
    final items = page?.items ?? const <ConnectionRequest>[];
    final counts = page?.counts;
    String label(String key, int? n) => n == null ? w[key] : '${w[key]} · $n';
    final statuses = {
      RequestStatus.newRequest: label('spqNew', counts?.created),
      RequestStatus.inReview: label('spqInReview', counts?.inReview),
      RequestStatus.approved: label('spqApproved', counts?.approved),
      RequestStatus.rejected: label('spqRejected', counts?.rejected),
    };
    Widget row(ConnectionRequest r, bool selected, VoidCallback onTap) => V31QueueItem(
      key: Key('spq-${r.id}'),
      overline: [
        r.specialty(w.lang) ?? '',
        if ((r.city ?? '').isNotEmpty) '${r.city![0].toUpperCase()}${r.city!.substring(1)}',
      ].where((v) => v.isNotEmpty).join(' · '),
      title: r.name,
      subtitle: r.partnerName,
      age: v31Age(context, r.createdAt),
      selected: selected,
      onTap: onTap,
    );
    final total = page?.total ?? 0;
    final phone = _phone == true;
    final pending = phone && _view == 'pending';
    final pager = pending || total <= _size
        ? null
        : ReviewPager(
            from: _offset + 1,
            to: _offset + items.length,
            canPrev: _offset > 0,
            canNext: _offset + items.length < total,
            onPrev: () => _show(() => _offset -= _size),
            onNext: () => _show(() => _offset += _size),
          );
    return Column(
      key: const Key('spq-body'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (phone) ...[
          if (widget.tabs.isNotEmpty) V31ChipRow(children: widget.tabs),
          _phoneChips(context, counts, statuses),
        ] else
          V31ChipRow(
            children: [
              ...widget.tabs,
              V31MenuChip(
                key: const Key('spq-status'),
                label: l['status'],
                values: {for (final e in statuses.entries) e.key.wire: e.value},
                value: _status.wire,
                onChanged: (v) => _show(() {
                  _status = RequestStatus.parse(v ?? _status.wire);
                  _offset = 0;
                }),
              ),
              ..._filters(),
            ],
          ),
        Expanded(
          child: page != null && ignoredRequestFilter(items, company: _partner, city: _city)
              ? const SpecialistFilterIgnored()
              : ModerationQueueBody(
                  loaded: page != null,
                  error: _error,
                  empty: items.isEmpty,
                  onReload: _load,
                  capped: pending && total > items.length ? items.length : null,
                  wide: (context) {
                    final selected = items.firstWhere((r) => r.id == _selected, orElse: () => items.first);
                    return V31Workspace(
                      queue: Column(
                        children: [
                          Expanded(child: ListView(children: [for (final r in items) row(r, r.id == selected.id, () => setState(() => _selected = r.id))])),
                          ?pager,
                        ],
                      ),
                      detail: SpecialistRequestRecord(
                        key: Key('spq-record-${selected.id}-${selected.status.wire}'),
                        api: widget.api,
                        request: selected,
                        onDecided: _load,
                      ),
                      side: SingleChildScrollView(child: _company(context, selected)),
                    );
                  },
                  rows: [
                    for (final r in items)
                      Builder(
                        builder: (context) => (phone ? _phoneRow : row)(r, false, () {
                          final navigator = Navigator.of(context);
                          v31OpenRecord(context, r.name, SpecialistRequestRecord(api: widget.api, request: r, onDecided: _load, onDone: navigator.pop));
                        }),
                      ),
                    ?pager,
                  ],
                ),
        ),
      ],
    );
  }
}
