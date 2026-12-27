import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../specialists/specialist_requests_api.dart';
import 'admins/admin_parts.dart';
import 'admins/operator_dialogs.dart' show showReasonDialog;
import 'localization/wire_strings.dart';
import 'paged_view.dart';
import 'wire_errors.dart';
import '../realtime/live.dart';

/// Connection requests of specialists (slot 027): status tabs with the server counters, search, and the decision actions.
/// Approve verifies the specialist, reject restricts the account and needs a reason; a decided request is final.
class SpecialistRequestsView extends StatefulWidget {
  const SpecialistRequestsView({super.key, required this.api});
  final SpecialistRequestsApi api;

  @override
  State<SpecialistRequestsView> createState() => _SpecialistRequestsViewState();
}

class _SpecialistRequestsViewState extends State<SpecialistRequestsView> {
  RequestStatus _status = RequestStatus.newRequest;
  String _query = '';
  int _version = 0;
  RequestCounts? _counts;
  String? _busy;
  Timer? _debounce;
  final _search = TextEditingController();

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<({int total, List<ConnectionRequest> items})> _fetch(int offset, int limit) async {
    final page = await widget.api.requests(status: _status, query: _query, limit: limit, offset: offset);
    if (mounted) setState(() => _counts = page.counts);
    return (total: page.total, items: page.items);
  }

  Future<void> _decide(ConnectionRequest r, RequestStatus decision) async {
    if (_busy != null) return;
    final w = WireStrings.of(context);
    String? reason;
    if (decision == RequestStatus.rejected) {
      reason = await showReasonDialog(
        context,
        title: w['spqRejectTitle'],
        body: r.name,
        confirm: w['spqReject'],
        label: w['spqReason'],
        required: true,
      );
      if (reason == null) return;
    }
    setState(() => _busy = r.id);
    try {
      await widget.api.decide(r.id, decision, reason: reason);
      if (mounted) setState(() => _version++);
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wireErrorText(context, e))));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _setStatus(RequestStatus s) => setState(() {
    _status = s;
    _version++;
  });

  Widget _tabs(WireStrings w) {
    final c = _counts;
    String label(String key, int? n) => n == null ? w[key] : '${w[key]} ($n)';
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md),
      child: Row(
        children: [
          for (final (s, key, n) in [
            (RequestStatus.newRequest, 'spqNew', c?.created),
            (RequestStatus.inReview, 'spqInReview', c?.inReview),
            (RequestStatus.approved, 'spqApproved', c?.approved),
            (RequestStatus.rejected, 'spqRejected', c?.rejected),
          ])
            TopTab(label: label(key, n), selected: _status == s, onTap: () => _setStatus(s)),
        ],
      ),
    );
  }

  Widget _row(ConnectionRequest r, WireStrings w) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final busy = _busy != null;
    final open = r.status == RequestStatus.newRequest || r.status == RequestStatus.inReview;
    final specialty = r.specialty(w.lang);
    return ZCard(
      key: Key('spq-${r.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialsAvatar(name: r.name),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.name, style: t.titleSmall),
                    if ((r.phone ?? '').isNotEmpty) Text(r.phone!, style: t.bodySmall?.copyWith(color: z.muted)),
                  ],
                ),
              ),
              ZStatusBadge(kind: _kind(r.status), label: w.wire('spqSt', r.status.wire)),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          Text(
            [
              if (specialty != null && specialty.isNotEmpty) specialty,
              r.partnerName,
              if ((r.city ?? '').isNotEmpty) r.city!,
              wireStamp(r.createdAt),
            ].join(' · '),
            style: t.bodySmall?.copyWith(color: z.muted),
          ),
          if ((r.reason ?? '').isNotEmpty) Text('${w['spqReason']}: ${r.reason}', style: t.bodySmall),
          if (open) ...[
            const SizedBox(height: ZSpace.sm),
            Wrap(
              spacing: ZSpace.xs,
              runSpacing: ZSpace.xs,
              children: [
                if (r.status == RequestStatus.newRequest)
                  OutlinedButton(
                    key: Key('spq-review-${r.id}'),
                    style: inlineButton,
                    onPressed: busy ? null : () => _decide(r, RequestStatus.inReview),
                    child: Text(w['spqTakeReview']),
                  ),
                FilledButton(
                  key: Key('spq-approve-${r.id}'),
                  style: inlineButton,
                  onPressed: busy ? null : () => _decide(r, RequestStatus.approved),
                  child: Text(w['spqApprove']),
                ),
                OutlinedButton(
                  key: Key('spq-reject-${r.id}'),
                  style: inlineButton,
                  onPressed: busy ? null : () => _decide(r, RequestStatus.rejected),
                  child: Text(w['spqReject']),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  ZStatusKind _kind(RequestStatus s) => switch (s) {
    RequestStatus.newRequest => ZStatusKind.pending,
    RequestStatus.inReview => ZStatusKind.confirmed,
    RequestStatus.approved => ZStatusKind.success,
    RequestStatus.rejected => ZStatusKind.declined,
  };

  @override
  Widget build(BuildContext context) {
    final w = WireStrings.of(context);
    return Column(
      key: const Key('spq-body'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tabs(w),
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: TextField(
            key: const Key('spq-search'),
            controller: _search,
            maxLength: 120,
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), () => setState(() {
                _query = v.trim();
                _version++;
              }));
            },
            decoration: InputDecoration(hintText: w['spqSearch'], prefixIcon: const Icon(Icons.search), isDense: true, counterText: ''),
          ),
        ),
        Expanded(
          child: PagedView<ConnectionRequest>(
            topics: LiveTopics.business,
            key: ValueKey('spq-${_status.wire}-$_query'),
            version: _version,
            fetch: _fetch,
            emptyText: w['spqEmpty'],
            itemBuilder: (context, r) => _row(r, w),
          ),
        ),
      ],
    );
  }
}
