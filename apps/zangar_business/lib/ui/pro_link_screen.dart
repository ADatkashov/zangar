import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'strings.dart';
import 'team_v31.dart';

/// BZ-V3-076: the specialist's ZANGAR Pro linking: the state and phone from the real specialist
/// record, how linking works and a refresh that re-reads the specialists list. The company name
/// behind the binding is not in the partner contract, so the row says «this company».
class ProLinkScreen extends StatefulWidget {
  const ProLinkScreen({super.key, required this.api, required this.specialist});
  final OrdersApi api;
  final Specialist specialist;

  @override
  State<ProLinkScreen> createState() => _ProLinkScreenState();
}

class _ProLinkScreenState extends State<ProLinkScreen> with LiveReload<ProLinkScreen> {
  late Specialist _specialist = widget.specialist;
  bool _busy = false;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.availability, RealtimeTopics.membership};

  @override
  Future<void> liveReload() async {
    final all = await widget.api.specialists();
    final person = all.where((p) => p.id == _specialist.id).firstOrNull;
    if (mounted && person != null) setState(() => _specialist = person);
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final all = await widget.api.specialists();
      if (!mounted) return;
      for (final person in all) {
        if (person.id == _specialist.id) setState(() => _specialist = person);
      }
    } catch (_) {
      // keep the last known record; the button stays available
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _fact(ZV31 z, String label, String value, Key key) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 12,
      children: [
        Text(label, style: ZV31Text.body.copyWith(color: z.inkMuted)),
        Text(value, key: key, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final linked = _specialist.linked;
    return TeamPage(
      title: s['proScreenTitle'],
      bottom: (context) => OutlinedButton(
        key: const Key('pro-link-refresh'),
        onPressed: _busy ? null : _refresh,
        child: Text(s['proLinkRefresh'], textAlign: TextAlign.center),
      ),
      builder: (context) {
        final z = ZV31.of(context);
        final steps = [
          (Icons.verified_user_outlined, s['proStep1'], s['proStep1Hint']),
          (Icons.call_outlined, s['proStep2'], s['proStep2Hint']),
          (Icons.check, s['proStep3'], null),
        ];
        return ListView(
          key: const Key('pro-link-screen'),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TeamTag(
                linked ? s['proActive'] : s['notLinked'],
                key: const Key('pro-link-pill'),
                labelKey: const Key('pro-link-status'),
                tone: linked ? TeamTone.success : TeamTone.warning,
              ),
            ),
            const SizedBox(height: 12),
            _fact(z, s['proEmployeePhone'], _specialist.phone ?? '—', const Key('pro-link-phone')),
            _fact(z, s['proBindLabel'], linked ? s['proBindHere'] : '—', const Key('pro-link-bind')),
            const SizedBox(height: 16),
            Semantics(header: true, child: Text(s['proStepsTitle'], style: ZV31Text.section.copyWith(color: z.ink))),
            const SizedBox(height: 8),
            for (final (icon, title, hint) in steps)
              ZV31ListRow(leading: TeamIconTile(icon), title: title, subtitle: hint),
          ],
        );
      },
    );
  }
}
