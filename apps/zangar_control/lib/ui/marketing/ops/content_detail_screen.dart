import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access_scope.dart';
import '../../../marketing/ops/content_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'content_actions.dart';
import 'content_labels.dart';
import 'content_links_fields.dart';
import 'content_log_screen.dart';
import 'content_text_card.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';
import 'store_check_card.dart';

typedef _Loaded = ({ContentItem item, Set<String> authors, String? campaign});

/// One library item: state, texts and the allowed next steps.
class ContentDetailScreen extends StatelessWidget {
  const ContentDetailScreen({super.key, required this.ops, required this.id});
  final MarketingOps ops;
  final String id;

  /// Everyone the server counts as an author: creator, submitter, version writers and who asked the agent. The
  /// extra reads only decide which buttons to show, so their failure leaves the server's refusal to speak.
  Future<_Loaded> _load() async {
    final item = await ops.content.get(id);
    final authors = {item.createdBy, ?item.submittedBy};
    try {
      authors.addAll((await ops.content.versions(id)).items.map((v) => v.author));
      final task = item.sourceTaskId;
      if (task != null) authors.add((await ops.agents.task(task)).requestedBy);
    } catch (_) {}
    String? campaign = item.campaignId;
    if (campaign != null) {
      try {
        final page = await ops.center.campaigns(limit: maxCampaignOptions);
        campaign = page.page.items.where((c) => c.id == item.campaignId).firstOrNull?.name ?? campaign;
      } catch (_) {}
    }
    return (item: item, authors: authors, campaign: campaign);
  }

  @override
  Widget build(BuildContext context) => OpsPage(
    title: Loc.of(context)['mct.item'],
    body: OpsLoad<_Loaded>(prefix: 'content-item', load: _load, builder: _body),
  );

  Widget _body(BuildContext context, _Loaded d, VoidCallback reload) {
    final l = Loc.of(context);
    final item = d.item;
    final subject = AccessScope.subject(context);
    Widget line(String label, String? value) => value == null || value.isEmpty
        ? const SizedBox.shrink()
        : Padding(padding: const EdgeInsets.only(top: 4), child: SelectableText('${l[label]}: $value'));
    String stamp(DateTime? at, String? who) => [if (at != null) dateTime(at), ?who].join(' · ');
    final scheduled = item.scheduledOn;
    return ListView(key: const Key('content-item-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: [
      Text(item.name, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: ZSpace.xs),
      Wrap(spacing: ZSpace.xs, runSpacing: ZSpace.xs, children: [
        ZStatusBadge(key: const Key('content-item-status'), kind: contentStatusKind(item.status), label: codeLabel(l, 'mct.status', item.status)),
        ZStatusBadge(kind: ZStatusKind.neutral, label: l['mct.notPublished']),
      ]),
      OpsNote(l['mct.note']),
      line('mct.type', codeLabel(l, 'mct.type', item.type)),
      line('mct.version', '${item.version}'),
      line('mct.calendarDate', scheduled == null ? null : shortDate(DateTime.parse(scheduled))),
      line('mct.cityList', item.cities.join(', ')),
      line('mct.serviceList', item.services.join(', ')),
      line('mct.campaign', d.campaign),
      line('mct.createdBy', stamp(item.createdAt, item.createdBy)),
      line('mct.submittedBy', item.submittedBy),
      line('mct.decidedBy', item.decidedBy == null ? null : stamp(item.decidedAt, item.decidedBy)),
      line('mct.decisionNote', item.decisionNote),
      line('mct.sourceTask', item.sourceTaskId),
      const SizedBox(height: ZSpace.sm),
      ContentActions(
        api: ops.content,
        center: ops.center,
        options: ops.options,
        item: item,
        isAuthor: subject != null && d.authors.contains(subject),
        reload: reload,
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const Key('content-log-open'),
          style: inlineButton,
          onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => ContentLogScreen(api: ops.content, id: id, name: item.name))),
          icon: const Icon(Icons.history),
          label: Text(l['mct.log']),
        ),
      ),
      const SizedBox(height: ZSpace.xs),
      StoreCheckCard(api: ops.store, item: item),
      ContentTexts(variants: item.variants),
    ]);
  }
}
