import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/marketing_center_api.dart';
import '../../../marketing/ops/budget_api.dart' show paidChannels;
import '../../../marketing/ops/providers_api.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'ops_form.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// Server page limit used to offer campaigns.
const _campaignLimit = 100;

/// One simulation. An ad provider needs a paid campaign; a message provider only reports its own readiness.
class ProviderDryRunScreen extends StatefulWidget {
  const ProviderDryRunScreen({super.key, required this.api, required this.center, required this.provider});
  final ProvidersApi api;
  final MarketingCenterApi center;
  final Provider provider;

  @override
  State<ProviderDryRunScreen> createState() => _ProviderDryRunScreenState();
}

class _ProviderDryRunScreenState extends State<ProviderDryRunScreen> {
  String? _campaign;
  DryRunResult? _result;
  String? _error;
  bool _busy = false;

  bool get _ads => widget.provider.kind == 'ads';

  Future<void> _run() async {
    final l = Loc.of(context);
    final campaign = _ads ? _campaign : null;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await widget.api.dryRun(widget.provider.key, campaignId: campaign);
      // Another campaign may have been picked while this one was running.
      if (mounted && campaign == (_ads ? _campaign : null)) setState(() => _result = result);
    } catch (e) {
      if (mounted) setState(() => _error = opsFailure(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return OpsPage(
      title: '${l['ma.dryRun']} · ${widget.provider.name}',
      body: ListView(key: const Key('dry-scroll'), padding: const EdgeInsets.all(ZSpace.md), children: [
        OpsNote(l['ma.dryRunNote']),
        if (_ads) _campaignPicker(),
        const SizedBox(height: ZSpace.sm),
        FilledButton(key: const Key('dry-run'), onPressed: _busy || (_ads && _campaign == null) ? null : _run, child: Text(l['ma.run'])),
        if (_busy) const Padding(padding: EdgeInsets.only(top: ZSpace.sm), child: ZSkeleton(height: 56)),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: ZSpace.sm),
            child: Semantics(liveRegion: true, child: Text(_error!, key: const Key('dry-error'), style: TextStyle(color: Theme.of(context).colorScheme.error))),
          ),
        if (_result case final result?) ..._outcome(context, result),
      ]),
    );
  }

  Widget _campaignPicker() => OpsLoad<MktCampaignPage>(
    prefix: 'dry-campaigns',
    compact: true,
    load: () => widget.center.campaigns(limit: _campaignLimit),
    builder: (context, d, _) {
      final l = Loc.of(context);
      final paid = [for (final c in d.page.items) if (paidChannels.contains(c.channel)) c];
      if (paid.isEmpty) return OpsNote(l['ma.noPaidCampaigns']);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        opsSelect(
          'dry-campaign',
          l['ma.campaign'],
          _campaign,
          {for (final c in paid) c.id: '${c.name} · ${codeLabel(l, 'mcCh', c.channel)}'},
          (v) => setState(() {
            _campaign = v;
            _result = null;
            _error = null;
          }),
        ),
        if (d.page.total > _campaignLimit) OpsNote(l['mo.truncated']),
      ]);
    },
  );

  List<Widget> _outcome(BuildContext context, DryRunResult r) {
    final l = Loc.of(context);
    final ok = r.gateAllowed ?? r.wouldSend ?? false;
    final sample = r.sample;
    return [
      const SizedBox(height: ZSpace.md),
      Wrap(spacing: ZSpace.xs, runSpacing: ZSpace.xs, children: [
        ZStatusBadge(
          key: const Key('dry-verdict'),
          kind: ok ? ZStatusKind.success : ZStatusKind.danger,
          label: r.gateAllowed != null ? l[ok ? 'ma.gateOpen' : 'ma.gateBlocked'] : l[ok ? 'ma.wouldSend' : 'ma.wouldNotSend'],
        ),
        if (r.mock) ZStatusBadge(key: const Key('dry-mock'), kind: ZStatusKind.pending, label: l['ma.mockProvider']),
      ]),
      OpsNote(l['ma.nothingSent']),
      if (r.blockers.isNotEmpty) ...[
        OpsTitle(l['ma.blockers']),
        for (final b in r.blockers) Text('• ${_blocker(l, b)}'),
      ],
      if (r.problems.isNotEmpty) ...[
        OpsTitle(l['ma.problems']),
        for (final p in r.problems) Text('• $p'),
      ],
      if (r.note != null) OpsNote(r.note!),
      if (sample != null) ...[
        OpsTitle(l['ma.sample']),
        ZCard(
          key: const Key('dry-sample'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(l['ma.sampleNote'], style: TextStyle(color: Theme.of(context).colorScheme.error)),
            Text(sample.label, style: Theme.of(context).textTheme.bodySmall),
            Text('${l['ma.impressions']}: ${spaced(sample.impressions)}'),
            Text('${l['ma.clicks']}: ${spaced(sample.clicks)}'),
            Text('${l['ma.conversions']}: ${spaced(sample.conversions)}'),
          ]),
        ),
      ],
    ];
  }

  String _blocker(Loc l, DryRunBlocker b) {
    final key = 'mo.err.${b.code}';
    final text = l[key];
    return text == key ? b.message : text;
  }
}
