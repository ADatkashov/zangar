import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../partners/performance.dart';
import 'company_member_open.dart';
import 'company_parts.dart';
import 'localization/people_loc.dart';
import 'onboarding_screen.dart';
import 'paged_view.dart';
import 'people_v31.dart';
import 'strings.dart';

/// Right column of the companies frame (127:246471) for the selected company.
class CompanySidePanel extends StatefulWidget {
  const CompanySidePanel({super.key, required this.partner, required this.partners, required this.onOpen, this.orders});
  final ControlOrdersApi? orders;
  final Partner partner;
  final PartnersApi partners;
  final VoidCallback onOpen;

  @override
  State<CompanySidePanel> createState() => _CompanySidePanelState();
}

class _CompanySidePanelState extends State<CompanySidePanel> {
  late Future<List<Specialist>> _team = widget.partners.specialists(widget.partner.id);
  late Future<PerformanceReport>? _metrics = _fetchMetrics();

  Future<PerformanceReport>? _fetchMetrics() => switch (widget.partners) {
    final PerformanceApi api => api.performance(id: widget.partner.id, specialist: false),
    _ => null,
  };

  Future<void> _add() async {
    await addSpecialist(context, widget.partners, widget.partner.id);
    if (!mounted) return;
    setState(() {
      _team = widget.partners.specialists(widget.partner.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final p = PeopleStrings.of(context);
    final c = widget.partner;
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final section = ZV31Text.subtitle.copyWith(color: z.ink);
    return PSidePanel(
      key: const Key('company-panel'),
      footer: AccessScope.can(context, Perm.partnersManage)
          ? OutlinedButton.icon(
              key: const Key('biz-add-specialist'),
              style: outlineButton(context),
              onPressed: _add,
              icon: const Icon(Icons.add, size: 20),
              label: Text(p['addSpecialist']),
            )
          : null,
      children: [
        // The frame draws no button: the company's name leads to its card.
        Tooltip(
          message: p['openCompany'],
          child: InkWell(
            key: const Key('biz-open-card'),
            onTap: widget.onOpen,
            child: Text(c.name, style: ZV31Text.title.copyWith(color: z.ink)),
          ),
        ),
        Text([if ((c.city ?? '').isNotEmpty) c.city!, if ((c.phone ?? '').isNotEmpty) c.phone!].join(' · '), style: muted),
        const SizedBox(height: 16),
        Text(p['metrics30'], style: section),
        if (_metrics == null)
          Text(p['noMetrics'], style: muted)
        else
          FutureBuilder<PerformanceReport>(
            future: _metrics,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 96);
              final r = snapshot.data;
              if (r == null) {
                return LoadFailure(
                  error: snapshot.error ?? p['metricsFailed'],
                  onRetry: () => setState(() {
                    _metrics = _fetchMetrics();
                  }),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PLine(p['ordersCount'], '${r.orders30}'),
                  PLine(p['doneShare'], completionShare(r)),
                  const SizedBox(height: 4),
                  Text(p['allTime'], style: muted),
                  PLine(p['avgRating'], r.rating == null ? '—' : ratingText(s.lang, r.rating!)),
                  PLine(p['reviews'], '${r.reviews}'),
                ],
              );
            },
          ),
        const SizedBox(height: 16),
        Text(p['services'], style: section),
        PLine(p['servicesTotal'], '${c.servicesCount}'),
        const SizedBox(height: 16),
        Text(p['specialists'], style: section),
        FutureBuilder<List<Specialist>>(
          future: _team,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 72);
            if (snapshot.hasError) {
              return LoadFailure(
                error: snapshot.error!,
                onRetry: () => setState(() {
                  _team = widget.partners.specialists(c.id);
                }),
              );
            }
            final team = snapshot.data ?? const <Specialist>[];
            if (team.isEmpty) return Text(s['specialistNoTeam'], style: muted);
            return CompanyTeam(team: team, panel: true, onOpen: (member) => openCompanyMember(context, widget.partners, member, widget.orders));
          },
        ),
      ],
    );
  }
}
