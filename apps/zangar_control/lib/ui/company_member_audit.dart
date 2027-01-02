import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../partners/partners_api.dart';
import '../realtime/live.dart';
import 'strings.dart';
import 'wire_errors.dart';

/// Membership changes of one company (who, what, when), newest first. The caller shows it only to operators with
/// AUDIT_READ.
class CompanyMemberAudit extends StatefulWidget {
  const CompanyMemberAudit({super.key, required this.api, required this.partnerId});
  final MemberAuditApi api;
  final String partnerId;

  /// Server default page; the contract has no paging beyond it.
  static const limit = 100;

  @override
  State<CompanyMemberAudit> createState() => _CompanyMemberAuditState();
}

class _CompanyMemberAuditState extends State<CompanyMemberAudit> with AutomaticKeepAliveClientMixin {
  // The section sits low in the card's list: scrolling away must not reload it.
  @override
  bool get wantKeepAlive => true;

  late Future<List<MemberChange>> _changes = _fetch();

  Future<List<MemberChange>> _fetch() => widget.api.memberAudit(widget.partnerId, limit: CompanyMemberAudit.limit);

  Future<void> _refreshLive() => silently(_fetch, (changes) {
    if (mounted) setState(() { _changes = SynchronousFuture(changes); });
  });

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RealtimeRefresh(topics: LiveTopics.business, onRefresh: _refreshLive, child: _section(context));
  }

  Widget _section(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      key: const Key('member-audit'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s['memberAuditTitle'], style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: ZSpace.xs),
        FutureBuilder<List<MemberChange>>(
          future: _changes,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 72);
            if (snapshot.hasError) {
              return ZErrorState(
                title: s['dirFailed'],
                message: wireErrorText(context, snapshot.error!),
                retryLabel: s['retry'],
                onRetry: () => setState(() { _changes = _fetch(); }),
              );
            }
            final changes = snapshot.data ?? const <MemberChange>[];
            if (changes.isEmpty) return Text(s['memberAuditEmpty']);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final change in changes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: ZSpace.sm),
                    child: _Change(change),
                  ),
                if (changes.length >= CompanyMemberAudit.limit)
                  Text(s['memberAuditLatest'].replaceAll('{n}', '${CompanyMemberAudit.limit}')),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Change extends StatelessWidget {
  const _Change(this.change);
  final MemberChange change;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final at = change.occurredAt;
    String two(int n) => n.toString().padLeft(2, '0');
    // Unknown wire values pass through unchanged.
    String label(String prefix, String code) => s['$prefix$code'] == '$prefix$code' ? code : s['$prefix$code'];
    final invitation = change.action == 'INVITE_CREATED' || change.action == 'INVITE_REVOKED';
    final role = change.role;
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label('memberAct.', change.action), style: t.titleSmall),
          Text(
            '${two(at.day)}.${two(at.month)}.${at.year}, ${two(at.hour)}:${two(at.minute)}',
            style: t.bodySmall?.copyWith(color: z.muted),
          ),
          const SizedBox(height: ZSpace.xs),
          if (role != null) Text('${s['memberAuditRole']}: ${label('memberRole.', role)}', style: t.bodySmall),
          SelectableText('${s['memberAuditActor']}: ${change.actor}', style: t.bodySmall),
          SelectableText(
            '${s[invitation ? 'memberAuditInvite' : 'memberAuditMember']}: ${change.target}',
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }
}
