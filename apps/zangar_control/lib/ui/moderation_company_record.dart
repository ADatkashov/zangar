import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../admin/access.dart';
import '../admin/access_scope.dart';
import '../applications/applications_api.dart';
import '../realtime/live.dart';
import 'localization/moderation_v31_loc.dart';
import 'moderation_return_dialog.dart';
import 'paged_view.dart' show LoadFailure;
import 'review_v31_parts.dart';
import 'strings.dart';

typedef _Loaded = (ApplicationData, List<ApplicationData>);

/// One partner application with its history and the decision (frame 127:246063). With [side] the completeness and
/// history column is drawn next to the record, otherwise under it.
class CompanyApplicationRecord extends StatefulWidget {
  const CompanyApplicationRecord({super.key, required this.api, required this.id, required this.onDecided, this.side = false});
  final ApplicationsApi api;
  final String id;
  final Future<void> Function() onDecided;
  final bool side;

  @override
  State<CompanyApplicationRecord> createState() => _CompanyApplicationRecordState();
}

class _CompanyApplicationRecordState extends State<CompanyApplicationRecord> {
  _Loaded? _data;
  Object? _error;
  bool _busy = false;
  bool _authority = false;
  String? _logoUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<_Loaded> _read() async => (await widget.api.get(widget.id), await widget.api.history(widget.id));

  Future<void> _load() async {
    try {
      final data = await _read();
      if (mounted) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _refreshLive() => silently(_read, (data) {
    if (mounted && !_busy) setState(() => _data = data);
  });

  Future<void> _decide(ApplicationData data, String action) async {
    ReturnDetails? details;
    if (action == 'REJECT') {
      details = await showReturnDialog(context);
      if (details == null) return;
    }
    if (!mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.api.decide(
        widget.id,
        action: action,
        submissionId: data['submissionId'] as String,
        authorityVerified: _authority,
        reason: details?.reason,
        correctionStage: details?.stage,
        corrections: details?.corrections,
      );
    } on Exception {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['applicationFailed'])));
    } finally {
      if (mounted) {
        await _load();
        if (mounted) {
          setState(() {
            _busy = false;
            _authority = false;
          });
          await widget.onDecided();
        }
      }
    }
  }

  Future<void> _showLogo() async {
    try {
      final url = await widget.api.logo(widget.id);
      if (mounted) setState(() => _logoUrl = url);
    } on Exception {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['applicationFailed'])));
    }
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.applications, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final data = _data;
    if (data == null) {
      return _error == null
          ? const Center(child: CircularProgressIndicator())
          : LoadFailure(error: _error!, onRetry: _load);
    }
    final (application, history) = data;
    final record = V31Record(
      actions: _actions(application),
      children: [..._record(application), if (!widget.side) ...[const SizedBox(height: ZSpace.md), ..._context(application, history)]],
    );
    if (!widget.side) return record;
    final c = v31Of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: V31Pane(child: record)),
        const SizedBox(width: ZSpace.md),
        SizedBox(
          width: 300,
          child: V31Pane(
            child: SingleChildScrollView(
              child: DefaultTextStyle.merge(
                style: TextStyle(color: c.ink),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _context(application, history)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static Map<String, dynamic> _section(ApplicationData a, String key) => (a[key] as Map?)?.cast<String, dynamic>() ?? const {};

  static String _text(Map<String, dynamic> m, String key) => m[key]?.toString().trim() ?? '';

  List<Widget> _record(ApplicationData a) {
    final s = Strings.of(context);
    final l = ModStrings.of(context);
    final c = v31Of(context);
    final company = _section(a, 'company'), profile = _section(a, 'profile'), person = _section(a, 'representative');
    final status = a['status'] as String? ?? '';
    final official = _text(company, 'officialName');
    final title = _text(profile, 'tradeName').isEmpty ? official : _text(profile, 'tradeName');
    final submitted = DateTime.tryParse(a['submittedAt']?.toString() ?? '');
    String value(String raw) => switch (raw) {
      'LLP' => s['application_LLP'],
      'SOLE_TRADER' => s['application_SOLE_TRADER'],
      'home-services' => s['application_home_services'],
      _ => raw,
    };
    Widget line(String label, String raw) => raw.isEmpty ? const SizedBox.shrink() : V31Line(label, value(raw));
    final name = [_text(person, 'lastName'), _text(person, 'firstName'), _text(person, 'patronymic')].where((v) => v.isNotEmpty).join(' ');
    final city = _text(profile, 'city');
    return [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: ZSpace.sm,
        runSpacing: 4,
        children: [
          Text(title, style: ZV31Text.title.copyWith(color: c.ink)),
          V31Tag(label: s['application$status'], tone: V31Tone.primary, icon: Icons.info_outline),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        [official, if (submitted != null) l.count('submitted', v31Day(context, submitted))].where((v) => v.isNotEmpty).join(' · '),
        style: ZV31Text.caption.copyWith(color: c.inkMuted),
      ),
      V31Heading(l['registration']),
      line(s['application_legalForm'], _text(company, 'legalForm')),
      line(s['application_registrationNumber'], _text(company, 'registrationNumber')),
      line(s['application_sector'], _text(company, 'sector')),
      V31Heading(l['profile']),
      line(
        l['cityAddress'],
        [if (city.isNotEmpty) '${city[0].toUpperCase()}${city.substring(1)}', _text(profile, 'address')]
            .where((v) => v.isNotEmpty)
            .join(', '),
      ),
      line(s['application_phone'], _text(profile, 'phone')),
      line(s['application_whatsapp'], _text(profile, 'whatsapp')),
      line(s['application_description'], _text(profile, 'description')),
      if (a['hasLogo'] == true)
        if (_logoUrl case final url?)
          Image.network(
            url,
            height: 110,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => TextButton(onPressed: _showLogo, child: Text(s['retry'])),
          )
        else
          TextButton.icon(
            key: const Key('mod-logo'),
            style: v31Button(context),
            onPressed: _showLogo,
            icon: const Icon(Icons.image_outlined, size: 20),
            label: Text(s['applicationLogo']),
          ),
      V31Heading(l['representative']),
      line(l['nameRole'], [name, _text(person, 'position')].where((v) => v.isNotEmpty).join(', ')),
      line(s['application_email'], _text(person, 'email')),
    ];
  }

  List<Widget> _context(ApplicationData a, List<ApplicationData> history) {
    final s = Strings.of(context);
    final l = ModStrings.of(context);
    final c = v31Of(context);
    bool filled(String key) => _section(a, key).isNotEmpty;
    final status = a['status'] as String? ?? '';
    final open = status == 'DRAFT' || status == 'SUBMITTED' || status == 'UNDER_REVIEW' || status == 'REJECTED';
    return [
      V31Heading(l['completeness']),
      V31Line(l['representative'], l[filled('representative') ? 'filled' : 'missing']),
      V31Line(l['company'], l[filled('company') ? 'filled' : 'missing']),
      V31Line(l['profileShort'], l[filled('profile') ? 'filled' : 'missing']),
      V31Line(l['logo'], l[a['hasLogo'] == true ? 'uploaded' : 'none']),
      const SizedBox(height: ZSpace.sm),
      V31Heading(l['history']),
      for (final (i, entry) in history.indexed)
        V31TimelineItem(
          label: s['application${entry['status']}'],
          step: i == history.length - 1 && open ? V31Step.current : V31Step.done,
          time: switch (DateTime.tryParse(entry['occurredAt']?.toString() ?? '')) {
            final at? => v31Moment(context, at),
            _ => null,
          },
          note: [entry['reason'], entry['corrections']].whereType<String>().join('\n').nullIfEmpty,
        ),
      if (open) V31TimelineItem(label: l['decision'], step: V31Step.upcoming),
      const SizedBox(height: ZSpace.sm),
      Text(l['returnNote'], style: ZV31Text.caption.copyWith(color: c.inkMuted)),
    ];
  }

  List<Widget> _actions(ApplicationData a) {
    if (!AccessScope.can(context, Perm.partnersManage)) return const [];
    final s = Strings.of(context);
    final l = ModStrings.of(context);
    return switch (a['status']) {
      'SUBMITTED' => [
        FilledButton(
          key: const Key('mod-start'),
          style: v31Button(context),
          onPressed: _busy ? null : () => _decide(a, 'START'),
          child: Text(s['applicationStart']),
        ),
      ],
      'UNDER_REVIEW' => [
        CheckboxListTile(
          key: const Key('mod-authority'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _authority,
          onChanged: _busy ? null : (v) => setState(() => _authority = v == true),
          title: Text(s['applicationAuthority'], style: ZV31Text.body.copyWith(color: v31Of(context).ink)),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton(
            key: const Key('mod-return'),
            style: v31Button(context, foreground: v31Of(context).ink, outlined: true, width: 220),
            onPressed: _busy ? null : () => _decide(a, 'REJECT'),
            child: Text(l['return']),
          ),
        ),
        const SizedBox(height: ZSpace.xs),
        FilledButton(
          key: const Key('mod-approve'),
          style: v31Button(context),
          onPressed: _busy || !_authority ? null : () => _decide(a, 'APPROVE'),
          child: Text(s['applicationApprove']),
        ),
      ],
      _ => const [],
    };
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}
