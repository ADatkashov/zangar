import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'strings.dart';
import 'team_v31.dart';

/// BZ-V3-077: an outstanding invitation and sending it again (fresh 7-day window). The contract resends to the
/// stored number only, so the phone is read-only.
class InviteStatusScreen extends StatefulWidget {
  const InviteStatusScreen({super.key, required this.api, required this.specialist});
  final OrdersApi api;
  final Specialist specialist;

  @override
  State<InviteStatusScreen> createState() => _InviteStatusScreenState();
}

class _InviteStatusScreenState extends State<InviteStatusScreen> {
  late Specialist _specialist = widget.specialist;
  bool _busy = false;
  bool _failed = false;

  Future<void> _resend() async {
    if (_busy) return;
    final sent = Strings.of(context)['inviteResent'];
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final updated = await widget.api.resendInvite(_specialist.id);
      if (!mounted) return;
      setState(() {
        _specialist = updated;
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(sent)));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final status = _specialist.inviteStatus;
    return TeamPage(
      title: s['inviteTitle'],
      bottom: status == null
          ? null
          : (context) => FilledButton(
              key: const Key('employee-invite-resend'),
              onPressed: _busy ? null : _resend,
              child: Text(s['inviteResend'], textAlign: TextAlign.center),
            ),
      builder: (context) {
        final z = ZV31.of(context);
        final specialty = _specialist.specialtyFor(s.lang);
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          children: [
            TeamPersonHeader(name: _specialist.name, lines: [if (specialty != null) Text(specialty)]),
            const SizedBox(height: 20),
            if (status != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TeamTag(
                  status == 'pending' ? s['invitePending'] : s['inviteExpired'],
                  key: const Key('employee-invite-status'),
                  tone: TeamTone.warning,
                ),
              ),
            const SizedBox(height: 12),
            TeamField(
              label: s['companyPhone'],
              child: TextFormField(key: const Key('invite-phone'), initialValue: _specialist.phone ?? '—', readOnly: true),
            ),
            Text(s['inviteAccessHint'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            if (_failed) ...[
              const SizedBox(height: 12),
              Text(s['actionFailed'], key: const Key('invite-error'), style: ZV31Text.bodyStrong.copyWith(color: z.dangerFg)),
            ],
          ],
        );
      },
    );
  }
}
