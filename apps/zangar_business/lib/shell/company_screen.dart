import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../ui/strings.dart';
import '../ui/v31_company_kit.dart';
import '../ui/v31_work_theme.dart';
import 'company_load_error.dart';
import 'company_profile.dart';
import 'schedule_format.dart';

/// V3.1 «Компания» (BZ-V3-130): the read-only company data and the way to edit it.
class CompanyScreen extends StatefulWidget {
  const CompanyScreen({super.key, required this.loader, this.scheduleLoader, this.onEdit});
  final Future<CompanyProfile> Function(String lang) loader;
  final Future<List<WorkDay>> Function()? scheduleLoader;

  /// Null hides the edit button and says so.
  final Future<bool> Function(CompanyProfile profile)? onEdit;

  @override
  State<CompanyScreen> createState() => _CompanyScreenState();
}

class _CompanyScreenState extends State<CompanyScreen> {
  Future<CompanyProfile>? _future;
  Future<List<WorkDay>>? _schedule;
  String? _lang;

  void _load(String lang) {
    _lang = lang;
    _future = widget.loader(lang);
    _schedule = widget.scheduleLoader?.call();
  }

  void _retry() => setState(() => _load(_lang!));

  Future<void> _edit(CompanyProfile profile) async {
    final changed = await widget.onEdit!(profile);
    if (changed && mounted) _retry();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (_lang != s.lang) _load(s.lang);
    return V31WorkTheme(
      child: FutureBuilder<CompanyProfile>(
        future: _future,
        builder: (context, snapshot) {
          final profile = snapshot.data;
          return V31Page(
            title: s['companyScreenTitle'],
            backLabel: s['back'],
            footer: profile == null || widget.onEdit == null
                ? null
                : FilledButton(key: const Key('company-edit'), onPressed: () => _edit(profile), child: Text(s['companyEdit'], textAlign: TextAlign.center)),
            body: ListView(
              key: const Key('company-screen'),
              padding: const EdgeInsets.fromLTRB(v31Gutter, 16, v31Gutter, 24),
              children: [
                if (profile != null)
                  ..._content(context, s, profile)
                else if (snapshot.hasError)
                  CompanyLoadError(onRetry: _retry)
                else
                  const ZSkeleton(key: Key('company-loading'), height: 180),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _content(BuildContext context, Strings s, CompanyProfile profile) {
    final z = ZV31.of(context);
    final title = profile.tradeName ?? profile.legalName ?? s['account'];
    final registration = profile.registration;
    return [
      Row(children: [
        V31Avatar(title),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, key: const Key('company-trade-name'), style: ZV31Text.subtitle.copyWith(color: z.ink)),
            if (profile.legalName != null && profile.legalName != profile.tradeName)
              Text(profile.legalName!, key: const Key('company-legal-name'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ]),
        ),
      ]),
      if (profile.status.isNotEmpty) ...[
        const SizedBox(height: 16),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ZStatusBadge(
            key: const Key('company-status'),
            kind: profile.status == 'ACTIVE' ? ZStatusKind.success : ZStatusKind.neutral,
            label: profile.status == 'ACTIVE' ? s['companyChecked'] : profile.status,
          ),
        ),
      ],
      const SizedBox(height: 8),
      if (profile.isEmpty)
        Text(s['companyEmpty'], key: const Key('company-empty'), style: ZV31Text.body.copyWith(color: z.inkMuted))
      else ...[
        for (final (label, value) in [
          (s['companySectorShort'], profile.sector),
          (s['companyCity'], profile.city),
          (s['address'], profile.address),
          (s['companyPhone'], profile.phone),
          (s['companyWhatsapp'], profile.whatsapp),
        ])
          if (value != null) V31Fact(label, value),
        if (registration != null) V31Fact(s[registration.labelKey], registration.number, valueKey: const Key('company-registration-number')),
        // The frame omits these two; both are real company data, so they stay below its rows.
        if (profile.description != null) V31Fact(s['companyDescription'], profile.description!),
        if (_schedule != null)
          FutureBuilder<List<WorkDay>>(
            future: _schedule,
            builder: (context, week) {
              final days = week.data;
              if (days == null || days.isEmpty) return const SizedBox.shrink();
              return V31Fact(s['scheduleTitle'], formatSchedule(s, days), valueKey: const Key('company-row-schedule'));
            },
          ),
        const SizedBox(height: 4),
        V31Note(s['companyLegalNote']),
      ],
      if (widget.onEdit == null) ...[
        const SizedBox(height: 8),
        KeyedSubtree(key: const Key('company-edit-blocked'), child: V31Note(s['companyEditBlocked'])),
      ],
    ];
  }
}
