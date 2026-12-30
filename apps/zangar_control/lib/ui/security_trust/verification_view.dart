import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../verification/verification_api.dart';
import '../admins/admin_parts.dart';
import '../paged_view.dart';
import 'trust_parts.dart';
import 'trust_strings.dart';
import 'verification_detail.dart';
import 'verification_dialogs.dart';

/// The verification queue: search, filters and server paging.
class VerificationView extends StatefulWidget {
  const VerificationView({super.key, required this.api, required this.canManage});
  final VerificationApi api;
  final bool canManage;

  @override
  State<VerificationView> createState() => _VerificationViewState();
}

class _VerificationViewState extends State<VerificationView> {
  String? _status, _subject, _type;
  String _query = '';
  int _version = 0;

  Future<void> _open(String id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VerificationPage(api: widget.api, id: id, canManage: widget.canManage),
      ),
    );
    if (mounted) setState(() => _version++);
  }

  Widget _drop(TrustStrings s, String name, String? value, List<String> codes, ValueChanged<String?> onChanged) => FilterDrop(
    key: Key('verification-filter-$name'),
    label: s['v.$name'],
    allLabel: s['all'],
    value: value,
    width: 220,
    values: {for (final c in codes) c: s['v.$c']},
    onChanged: (v) => setState(() => onChanged(v)),
  );

  /// One scrolling line, so large text on a small phone still leaves room for the queue.
  Widget _filters(TrustStrings s) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
    child: Row(
      spacing: ZSpace.sm,
      children: [
        SizedBox(
          width: 260,
          child: TextField(
            key: const Key('verification-search'),
            maxLength: 120,
            textInputAction: TextInputAction.search,
            onSubmitted: (v) => setState(() => _query = v.trim()),
            decoration: InputDecoration(labelText: s['v.search'], prefixIcon: const Icon(Icons.search), isDense: true, counterText: ''),
          ),
        ),
        _drop(s, 'status', _status, verificationStatuses, (v) => _status = v),
        _drop(s, 'subjectType', _subject, verificationSubjects, (v) => _subject = v),
        _drop(s, 'type', _type, verificationTypes, (v) => _type = v),
      ],
    ),
  );

  Widget _row(TrustStrings s, Verification v) => ZCard(
    key: Key('verification-${v.id}'),
    onTap: () => _open(v.id),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${v.subjectName} · ${s['v.${v.type}']}', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: ZSpace.xs),
              TrustBadges([
                verificationBadge(s, v.status),
                if (v.appealed) ZStatusBadge(kind: ZStatusKind.pending, label: s['v.appeal']),
                if (v.resubmission) ZStatusBadge(kind: ZStatusKind.neutral, label: s['v.resubmission']),
              ]),
              if (v.subjectType == 'specialist') TrustLine(s['v.company'], v.partnerName),
              if (v.submittedAt != null) TrustLine(s['v.submitted'], trustWhen(s, v.submittedAt!)),
            ],
          ),
        ),
        const Icon(Icons.chevron_right),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = TrustStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _filters(s),
        Expanded(
          child: PagedView<Verification>(
            key: ValueKey((_status, _subject, _type, _query)),
            version: _version,
            fetch: (offset, limit) => widget.api.queue(status: _status, subjectType: _subject, type: _type, q: _query, limit: limit, offset: offset),
            emptyText: s['v.empty'],
            forbidden: trustForbidden(s),
            itemBuilder: (context, v) => _row(s, v),
          ),
        ),
      ],
    );
  }
}
