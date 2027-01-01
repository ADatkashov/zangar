import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/marketing_center_api.dart';
import '../../../marketing/ops/campaigns_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../../marketing/ops/options_api.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import '../marketing_lists.dart' show marketingTone;
import '../phone/phone_parts.dart';
import 'option_field.dart';

/// One campaign as the phone frames 9630:427696 – 9630:428617 draw it: the two states, the facts, the steps as a column
/// of buttons and the history.
class CampaignPhoneBody extends StatelessWidget {
  const CampaignPhoneBody({super.key, required this.ops, required this.row, required this.campaign, required this.history, required this.facts, required this.actions});
  final MarketingOps ops;
  final MktCampaignRow row;
  final Campaign campaign;
  final List<CampaignEvent> history;
  final List<(String, String?)> facts;
  final Widget actions;

  /// A draft takes the colour of where its approval stands.
  ZV31Tone get _tone => campaign.status != 'DRAFT'
      ? marketingTone(campaign.status)
      : switch (campaign.approvalStatus) {
          'pending' => ZV31Tone.warning,
          'rejected' => ZV31Tone.danger,
          'approved' => ZV31Tone.info,
          _ => ZV31Tone.neutral,
        };

  Widget _tag(Key key, String label, ZV31Tone tone) =>
      Align(alignment: Alignment.centerLeft, child: ZV31StatusTag(key: key, label, tone: tone, showIcon: false));

  /// Services and cities by their catalog names; the codes stand in while or when the catalog cannot be read.
  Widget _fact(Loc l, (String, String?) fact) {
    final (label, value) = fact;
    if (label == l['mct.serviceList']) {
      return _Named(label: label, codes: campaign.services, load: () => directionOptions(ops.options, l.lang));
    }
    if (label == l['mct.cityList']) return _Named(label: label, codes: campaign.cities, load: () => ops.options.cities(l.lang));
    return PhoneFact(label, value!);
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    // The list counted these; the frames do not draw them, but the phone rows no longer do either.
    final counted = row.spentTenge > 0 || row.views > 0 || row.orders > 0;
    return ListView(
      key: const Key('campaign-detail-scroll'),
      padding: phoneBodyPadding,
      children: [
        for (final child in [
          _tag(const Key('campaign-status'), codeLabel(l, 'mcSt', campaign.status), _tone),
          _tag(const Key('campaign-approval'), codeLabel(l, 'mk.approval', campaign.approvalStatus), ZV31Tone.neutral),
          for (final fact in facts)
            if (fact.$2 != null && fact.$2!.isNotEmpty) _fact(l, fact),
          if (counted) ...[
            PhoneFact(l['mcCampSpent'], tenge(row.spentTenge)),
            PhoneFact(l['mcCampViews'], spaced(row.views)),
            PhoneFact(l['mcCampOrders'], spaced(row.orders)),
          ],
          actions,
          PhoneHeading(l['mk.camp.history']),
          for (final e in history)
            PhoneFact(
              [if (e.at != null) dateTime(e.at!), e.actor, ?e.note].join(' · '),
              '${codeLabel(l, 'mk.event', e.action)} · ${codeLabel(l, 'mcSt', e.toStatus)}',
            ),
        ])
          Padding(padding: const EdgeInsets.only(bottom: 8), child: child),
      ],
    );
  }
}

class _Named extends StatefulWidget {
  const _Named({required this.label, required this.codes, required this.load});
  final String label;
  final List<String> codes;
  final Future<List<Option>> Function() load;

  @override
  State<_Named> createState() => _NamedState();
}

class _NamedState extends State<_Named> {
  Map<String, String> _names = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final options = await widget.load();
      if (mounted) setState(() => _names = {for (final o in options) o.code: o.name});
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => PhoneFact(widget.label, [for (final code in widget.codes) _names[code] ?? code].join(', '));
}
