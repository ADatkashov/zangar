import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../partners/partners_api.dart';
import '../partners/performance.dart';
import 'company_parts.dart';
import 'localization/people_loc.dart';
import 'paged_view.dart';
import 'people_v31.dart';
import 'strings.dart';

/// 127:252077, the phone company card: facts as rows, the team, then «add specialist» after the content.
class CompanyCardPhone extends StatelessWidget {
  const CompanyCardPhone({
    super.key,
    required this.partner,
    required this.team,
    required this.metrics,
    required this.onOpen,
    required this.onAdd,
    required this.onRetry,
  });
  final Partner partner;
  final Future<List<Specialist>> team;
  final Future<PerformanceReport>? metrics;
  final ValueChanged<Specialist> onOpen;
  final VoidCallback? onAdd;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final p = PeopleStrings.of(context);
    final z = ZV31.of(context);
    final active = partner.servicesCount > 0;
    return ListView(
      key: const Key('company-card'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Row(
          children: [
            Expanded(child: Text(partner.city ?? '—', style: ZV31Text.body.copyWith(color: z.inkMuted))),
            PTag(tone: active ? PTone.success : PTone.neutral, label: active ? s['bizStActive'] : s['bizStEmpty']),
          ],
        ),
        if (metrics != null)
          FutureBuilder<PerformanceReport>(
            future: metrics,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 96);
              final r = snapshot.data;
              if (r == null) return LoadFailure(error: snapshot.error ?? p['metricsFailed'], onRetry: onRetry);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PLine(p['orders30'], '${r.orders30}'),
                  PLine(p['doneShare'], completionShare(r)),
                  PLine(p['rating'], r.rating == null ? '—' : ratingText(s.lang, r.rating!)),
                ],
              );
            },
          ),
        PLine(s['bizThServices'], '${partner.servicesCount}'),
        if ((partner.phone ?? '').isNotEmpty) PLine(s['bizPhone'], partner.phone!),
        const SizedBox(height: ZSpace.sm),
        Text(s['bizThSpecialists'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
        FutureBuilder<List<Specialist>>(
          future: team,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(height: 72);
            if (snapshot.hasError) return LoadFailure(error: snapshot.error!, onRetry: onRetry);
            final people = snapshot.data ?? const <Specialist>[];
            if (people.isEmpty) return Text(s['specialistNoTeam'], style: ZV31Text.caption.copyWith(color: z.inkMuted));
            return Column(
              children: [
                for (final sp in people)
                  ListTile(
                    key: Key('company-member-${sp.id}'),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.person_outline, color: z.inkMuted),
                    title: Text(sp.name, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                    subtitle: Text(
                      sp.linked ? s['onbLinked'] : s['onbNotLinked'],
                      style: ZV31Text.caption.copyWith(color: z.inkMuted),
                    ),
                    trailing: Icon(Icons.chevron_right, color: z.inkMuted),
                    onTap: () => onOpen(sp),
                  ),
              ],
            );
          },
        ),
        if (onAdd != null) ...[
          const SizedBox(height: ZSpace.sm),
          OutlinedButton(
            key: const Key('company-add-specialist'),
            style: outlineButton(context),
            onPressed: onAdd,
            child: Text(p['addSpecialist']),
          ),
        ],
      ],
    );
  }
}
