import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../admin/access.dart' show Perm;
import '../../../admin/access_scope.dart';
import '../../../marketing/ops/links_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../form_page.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'link_form.dart';
import 'ops_dialogs.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// The deep link registry with anonymous open and install totals.
class LinksView extends StatefulWidget {
  const LinksView({super.key, required this.ops});
  final MarketingOps ops;

  @override
  State<LinksView> createState() => _LinksViewState();
}

class _LinksViewState extends State<LinksView> {
  Future<void> _create(VoidCallback reload) async {
    if (await pushFormPage(context, LinkForm(ops: widget.ops)) == true && mounted) reload();
  }

  Future<void> _deactivate(DeepLink link, VoidCallback reload) async {
    final l = Loc.of(context);
    final ok = await opsConfirm(
      context,
      title: l['mk.link.deactivate'],
      message: '${link.code}: ${l['mk.link.deactivateBody']}',
      confirmLabel: l['mk.link.deactivate'],
      danger: true,
    );
    if (ok == null || !mounted) return;
    if (await runOps(context, () => widget.ops.links.deactivate(link.code))) reload();
  }

  @override
  Widget build(BuildContext context) => OpsLoad<LinkList>(prefix: 'links', load: widget.ops.links.list, builder: _body);

  Widget _body(BuildContext context, LinkList d, VoidCallback reload) {
    final l = Loc.of(context);
    final write = AccessScope.can(context, Perm.marketingWrite);
    return ListView(
      key: const Key('links-scroll'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        if (!d.enabled) OpsNote(l['mk.link.off']),
        if (!d.domainConfigured) OpsNote(l['mk.link.noDomain']),
        OpsNote(l['mk.link.countsNote']),
        if (write)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const Key('link-create'),
              style: inlineButton,
              onPressed: () => _create(reload),
              icon: const Icon(Icons.add),
              label: Text(l['mk.link.create']),
            ),
          ),
        const SizedBox(height: ZSpace.sm),
        if (d.items.isEmpty) OpsEmpty(key: const Key('links-empty'), title: l['mk.link.empty']),
        for (final link in d.items) _card(context, link, write, reload),
      ],
    );
  }

  Widget _card(BuildContext context, DeepLink k, bool write, VoidCallback reload) {
    final l = Loc.of(context);
    final expired = k.expiresAt != null && k.expiresAt!.isBefore(DateTime.now().toUtc().add(const Duration(hours: 5)));
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: ZCard(
        key: Key('link-${k.code}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: ZSpace.xs,
              runSpacing: ZSpace.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(k.code, style: Theme.of(context).textTheme.titleSmall),
                ZStatusBadge(
                  kind: k.active && !expired ? ZStatusKind.success : ZStatusKind.neutral,
                  label: l[!k.active ? 'mk.link.inactive' : (expired ? 'mk.link.expired' : 'mk.link.active')],
                ),
              ],
            ),
            Text([codeLabel(l, 'mk.target', k.target), ?k.targetRef, k.vertical, ?k.city, '${k.utmSource}/${k.utmMedium}'].join(' · ')),
            Text('${l['mk.link.opens']}: ${k.opens} · ${l['mk.link.installs']}: ${k.installs}', key: Key('link-counts-${k.code}')),
            if (k.expiresAt != null) Text('${l['mk.link.expires']}: ${shortDate(k.expiresAt!)}'),
            if (k.url != null) OpsLink(k.url!) else SelectableText(k.path),
            if (write && k.active)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: Key('link-off-${k.code}'),
                  style: inlineButton,
                  onPressed: () => _deactivate(k, reload),
                  child: Text(l['mk.link.deactivate']),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
