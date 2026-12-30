import 'package:material_ui/material_ui.dart';

import '../../../marketing/ops/partner_leads_api.dart';
import '../../localization/loc.dart';
import 'ops_widgets.dart';

/// The retention rule of unprocessed leads as the server applies it, so operators know contacts will disappear.
class PartnerRetentionNote extends StatefulWidget {
  const PartnerRetentionNote({super.key, required this.api});
  final PartnerLeadsApi api;

  @override
  State<PartnerRetentionNote> createState() => _PartnerRetentionNoteState();
}

class _PartnerRetentionNoteState extends State<PartnerRetentionNote> {
  late final Future<RetentionPolicy> _policy = widget.api.retention();

  @override
  Widget build(BuildContext context) => FutureBuilder<RetentionPolicy>(
    future: _policy,
    builder: (context, snapshot) {
      final l = Loc.of(context);
      final p = snapshot.data;
      if (snapshot.hasError) return OpsNote(l['mo.lead.policyError']);
      if (p == null) return const SizedBox.shrink();
      if (!p.enabled) return OpsNote(l['mo.lead.policyOff']);
      final rule = l[p.action == 'delete' ? 'mo.lead.policyDelete' : 'mo.lead.policyAnonymise'].replaceFirst('{days}', '${p.days}');
      final counts = l['mo.lead.policyCounts']
          .replaceFirst('{due}', '${p.dueNow}')
          .replaceFirst('{removed}', '${p.removed}');
      return OpsNote(key: const Key('lead-policy'), '$rule $counts');
    },
  );
}
