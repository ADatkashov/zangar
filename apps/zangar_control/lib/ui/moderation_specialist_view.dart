import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../realtime/live.dart';
import '../specialists/specialist_requests_api.dart';
import 'localization/moderation_v31_loc.dart';
import 'localization/wire_strings.dart';
import 'moderation_queue_states.dart';
import 'moderation_specialist_record.dart';
import 'review_pager.dart';
import 'review_v31_parts.dart';

/// Specialist connection requests (frame 127:246117), server-paged and searched.
class SpecialistModerationView extends StatefulWidget {
  const SpecialistModerationView({super.key, required this.api, required this.tabs});
  final SpecialistRequestsApi api;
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<ConnectionRequestPage> _read() =>
      widget.api.requests(status: _status, query: _query, limit: _size, offset: _offset);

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
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.business, onRefresh: _load, child: _screen(context));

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
    final pager = total <= _size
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
            SizedBox(
              width: 300,
              child: TextField(
                key: const Key('spq-search'),
                maxLength: 120,
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 350), () => _show(() {
                    _query = v.trim();
                    _offset = 0;
                  }));
                },
                decoration: InputDecoration(
                  hintText: w['spqSearch'],
                  prefixIcon: const Icon(Icons.search, size: 18),
                  isDense: true,
                  counterText: '',
                ),
              ),
            ),
          ],
        ),
        Expanded(
          child: ModerationQueueBody(
            loaded: page != null,
            error: _error,
            empty: items.isEmpty,
            onReload: _load,
            wide: (context) {
              final selected = items.firstWhere((r) => r.id == _selected, orElse: () => items.first);
              return V31Workspace(
                queue: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        children: [for (final r in items) row(r, r.id == selected.id, () => setState(() => _selected = r.id))],
                      ),
                    ),
                    ?pager,
                  ],
                ),
                detail: SpecialistRequestRecord(
                  key: Key('spq-record-${selected.id}-${selected.status.wire}'),
                  api: widget.api,
                  request: selected,
                  onDecided: _load,
                ),
                side: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [V31Heading(l['company']), V31Line(l['name'], selected.partnerName)],
                  ),
                ),
              );
            },
            rows: [
              for (final r in items)
                Builder(
                  builder: (context) => row(r, false, () {
                    final navigator = Navigator.of(context);
                    v31OpenRecord(
                      context,
                      r.name,
                      SpecialistRequestRecord(api: widget.api, request: r, onDecided: _load, onDone: navigator.pop),
                    );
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
