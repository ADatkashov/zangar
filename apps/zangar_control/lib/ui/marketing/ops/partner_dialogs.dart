import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/ops/partner_leads_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import 'ops_form.dart';

Widget _dialog(BuildContext context, String title, List<Widget> fields, VoidCallback? onSave) {
  final l = Loc.of(context);
  return AlertDialog(
    title: Text(title),
    content: SizedBox(
      width: 360,
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final f in fields) Padding(padding: const EdgeInsets.only(top: ZSpace.sm), child: f),
        ]),
      ),
    ),
    actions: [
      TextButton(style: inlineButton, onPressed: () => Navigator.pop(context), child: Text(l['mo.cancel'])),
      FilledButton(key: const Key('ops-confirm'), style: inlineButton, onPressed: onSave, child: Text(l['mo.save'])),
    ],
  );
}

/// New stage, with the reason a lost lead needs. Pops `(stage, lostReason)`; the server checks the transition.
class StageDialog extends StatefulWidget {
  const StageDialog({super.key, required this.current});
  final String current;

  @override
  State<StageDialog> createState() => _StageDialogState();
}

class _StageDialogState extends State<StageDialog> {
  String? _stage;
  String? _reason;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final ready = _stage != null && (_stage != 'LOST' || _reason != null);
    return _dialog(context, l['mo.lead.changeStage'], [
      opsSelect('stage-to', l['mo.status'], null, {
        for (final s in leadStages)
          if (s != widget.current) s: l['mo.stage.$s'],
      }, (v) => setState(() {
        _stage = v;
        _reason = null; // the reason dropdown starts empty again
      })),
      if (_stage == 'LOST')
        opsSelect('stage-reason', l['mo.lead.lostReason'], null, {for (final r in leadLostReasons) r: l['mo.lost.$r']}, (v) => setState(() => _reason = v)),
    ], ready ? () => Navigator.pop(context, (_stage!, _stage == 'LOST' ? _reason : null)) : null);
  }
}

/// Records that a contact happened; nothing is sent. Pops `(channel, outcome)`.
class ContactDialog extends StatefulWidget {
  const ContactDialog({super.key});

  @override
  State<ContactDialog> createState() => _ContactDialogState();
}

class _ContactDialogState extends State<ContactDialog> {
  String? _channel;
  String? _outcome;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return _dialog(context, l['mo.lead.logContact'], [
      Text(l['mo.lead.contactNote']),
      opsSelect('contact-channel', l['mo.channel'], null, {for (final c in contactChannels) c: l['mo.cch.$c']}, (v) => setState(() => _channel = v)),
      opsSelect('contact-outcome', l['mo.lead.outcome'], null, {for (final o in contactOutcomes) o: l['mo.out.$o']}, (v) => setState(() => _outcome = v)),
    ], _channel == null || _outcome == null ? null : () => Navigator.pop(context, (_channel!, _outcome!)));
  }
}
