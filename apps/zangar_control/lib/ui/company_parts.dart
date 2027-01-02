import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../partners/partners_api.dart';
import '../partners/performance.dart';
import 'localization/people_loc.dart';
import 'people_v31.dart';
import 'strings.dart';

/// Tags of one team member: whether the documents were checked and whether the account is restricted.
(PTone, String) specialistCheck(Strings s, PeopleStrings p, {required bool verified, required bool restricted}) => restricted
    ? (PTone.danger, s['spRestrictedYes'])
    : verified
    ? (PTone.success, s['spVerifiedYes'])
    : (PTone.warning, p['waitsCheck']);

/// Team rows of a company: a mark, the name, one line about the account and a way into the profile. The card
/// (127:249091) marks with a person, the side panel (127:246471) with initials and says who still waits for a check.
class CompanyTeam extends StatelessWidget {
  const CompanyTeam({super.key, required this.team, required this.onOpen, this.panel = false});
  final List<Specialist> team;
  final ValueChanged<Specialist> onOpen;
  final bool panel;

  String _line(Strings s, PeopleStrings p, Specialist sp) => panel && sp.restricted
      ? s['spRestrictedYes']
      : panel && !sp.verified
      ? p['waitsCheck']
      : sp.linked
      ? s['onbLinked']
      : s['onbNotLinked'];

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final p = PeopleStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final sp in team)
          ListTile(
            key: Key('team-${sp.id}'),
            contentPadding: EdgeInsets.zero,
            onTap: () => onOpen(sp),
            leading: panel
                ? PAvatar(name: sp.name, size: 40)
                : Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusTag)),
                    child: Icon(Icons.person_outline, size: 20, color: z.ink),
                  ),
            title: Text(sp.name, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            subtitle: Text(_line(s, p, sp), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            trailing: Icon(Icons.chevron_right, color: z.inkMuted),
          ),
      ],
    );
  }
}

/// Share of the last 30 days' orders that were completed.
String completionShare(PerformanceReport r) => r.orders30 == 0 ? '—' : '${(r.completed30 * 100 / r.orders30).round()}%';

String ratingText(String lang, double value) {
  final text = value.toStringAsFixed(1);
  return lang == 'en' ? text : text.replaceAll('.', ',');
}

/// Completed orders by month of creation: value above each bar, month below.
class MonthBars extends StatelessWidget {
  const MonthBars({super.key, required this.months});
  final List<PerformanceMonth> months;

  String _month(String lang, String value) {
    final n = int.tryParse(value.split('-').last);
    if (n == null || n < 1 || n > 12) return value;
    return (lang == 'kk'
        ? monthsKk
        : lang == 'en'
        ? monthsEn
        : monthsRu)[n - 1];
  }

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final lang = Strings.of(context).lang;
    final top = months.fold(1, (m, x) => x.completed > m ? x.completed : m);
    final label = ZV31Text.caption.copyWith(color: z.inkMuted);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final m in months)
          Expanded(
            child: MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  children: [
                    Text('${m.completed}', style: ZV31Text.captionStrong.copyWith(color: z.ink)),
                    const SizedBox(height: 4),
                    Container(
                      height: 4 + 172 * m.completed / top,
                      constraints: const BoxConstraints(maxWidth: 56),
                      decoration: BoxDecoration(color: z.primary, borderRadius: BorderRadius.circular(z.radiusTag)),
                    ),
                    const SizedBox(height: 4),
                    Text(_month(lang, m.month), style: label, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
