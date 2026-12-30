import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../partners/partners_api.dart';
import 'business_parts.dart';
import 'company_member_audit.dart';
import 'strings.dart';
import '../realtime/live.dart';

/// Where the operator wants to go from the company card.
enum CompanyAction { accrual, orders, rating }

/// Company card (018; ref 039 header and team list): a full page with Back, popping with the chosen [CompanyAction].
/// Company ID, employee phones and dates are not in the Control contract, so they are not shown. Role and invitation
/// history comes from the membership audit and needs AUDIT_READ.
class CompanyCardScreen extends StatefulWidget {
  const CompanyCardScreen({super.key, required this.partner, required this.partners, required this.actions});
  final Partner partner;
  final PartnersApi partners;

  /// Destinations the current backends can actually serve.
  final Set<CompanyAction> actions;

  @override
  State<CompanyCardScreen> createState() => _CompanyCardScreenState();
}

class _CompanyCardScreenState extends State<CompanyCardScreen> {
  late Future<List<Specialist>> _team = widget.partners.specialists(widget.partner.id);

  Future<void> _refreshLive() => silently(() => widget.partners.specialists(widget.partner.id), (team) {
    if (mounted) setState(() { _team = SynchronousFuture(team); });
  });

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.business, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final p = widget.partner;
    final active = p.servicesCount > 0;
    final trade = p.tradeName?.trim() ?? '';
    return Scaffold(
      appBar: AppBar(title: Text(s['bizFacts'])),
      body: ListView(
        key: const Key('company-card'),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: z.primary.withValues(alpha: 0.14),
                  child: Text(
                    companyInitials(p),
                    style: t.titleMedium?.copyWith(color: z.primary, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      if (trade.isNotEmpty && trade != p.name)
                        Text(trade, style: t.bodySmall?.copyWith(color: z.muted)),
                      const SizedBox(height: ZSpace.xs),
                      ZStatusBadge(
                        kind: active ? ZStatusKind.success : ZStatusKind.neutral,
                        label: active ? s['bizStActive'] : s['bizStEmpty'],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Column(
              children: [
                _fact(s['bizThCity'], p.city ?? '—'),
                _fact(s['bizThServices'], '${p.servicesCount}'),
                _fact(s['bizThOrders'], '${p.ordersCount}'),
                _fact(s['bizThSpecialists'], '${p.specialistsCount}'),
                if (p.createdAt != null) _fact(s['bizThCreated'], formatWhen(s.lang, p.createdAt!)),
                if ((p.phone ?? '').isNotEmpty) _fact(s['bizPhone'], p.phone!),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(s['bizThSpecialists'], style: t.titleSmall),
          const SizedBox(height: ZSpace.xs),
          FutureBuilder<List<Specialist>>(
            future: _team,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 72);
              if (snapshot.hasError) {
                return ZErrorState(
                  title: s['dirFailed'],
                  message: s['dirFailed'],
                  retryLabel: s['retry'],
                  onRetry: () => setState(() {
                    _team = widget.partners.specialists(p.id);
                  }),
                );
              }
              final team = snapshot.data ?? const <Specialist>[];
              if (team.isEmpty) return Text(s['specialistNoTeam']);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final sp in team)
                    Padding(
                      padding: const EdgeInsets.only(bottom: ZSpace.sm),
                      child: ZCard(
                        child: Row(
                          children: [
                            Icon(sp.linked ? Icons.link : Icons.link_off, size: 20, color: z.primary),
                            const SizedBox(width: ZSpace.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(sp.name, style: t.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                                  Text(
                                    sp.linked ? s['onbLinked'] : s['onbNotLinked'],
                                    style: t.bodySmall?.copyWith(color: z.muted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          if (widget.actions.isNotEmpty) const SizedBox(height: ZSpace.md),
          for (final (action, key, icon, label) in [
            (CompanyAction.accrual, 'biz-accrual', Icons.payments_outlined, s['finPayoutDetails']),
            (CompanyAction.orders, 'biz-orders', Icons.history, s['spOrdersHistory']),
            (CompanyAction.rating, 'biz-performance', Icons.star_outline, s['perfTitle']),
          ])
            if (widget.actions.contains(action))
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm),
                child: OutlinedButton.icon(
                  key: Key(key),
                  onPressed: () => Navigator.of(context).pop(action),
                  icon: Icon(icon),
                  label: Text(label),
                ),
              ),
          if (widget.partners case final MemberAuditApi audit when AccessScope.can(context, Perm.auditRead)) ...[
            const SizedBox(height: ZSpace.md),
            CompanyMemberAudit(api: audit, partnerId: p.id),
          ],
        ],
      ),
    );
  }

  Widget _fact(String label, String value) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
