import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../localization/loc.dart';
import '../wired/failure.dart';
import 'ops_parts.dart';

/// Platform payment mode, read only (ref 029 shows editable settings; the contract has no write and the mode is owner-gated).
class PaymentModeView extends StatefulWidget {
  const PaymentModeView({super.key, required this.api, this.onLoaded});
  final FinanceApi api;
  final ValueChanged<PaymentModeInfo>? onLoaded;

  @override
  State<PaymentModeView> createState() => _PaymentModeViewState();
}

class _PaymentModeViewState extends State<PaymentModeView> {
  PaymentModeInfo? _info;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final info = await widget.api.paymentMode();
      if (!mounted) return;
      setState(() => _info = info);
      widget.onLoaded?.call(info);
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  static String percent(int bps) => bps % 100 == 0 ? '${bps ~/ 100}%' : '${(bps / 100).toStringAsFixed(2)}%';

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final info = _info;
    if (info == null) {
      return _error == null
          ? ListView(padding: const EdgeInsets.all(ZSpace.md), children: const [ZSkeleton(height: 160)])
          : ZStateView(
              key: const Key('pm-error'),
              icon: Icons.error_outline,
              title: l['op.failed'],
              message: failureText(l, _error!),
              actionLabel: l['retry'],
              onAction: _load,
            );
    }
    final muted = ZangarColors.of(context).muted;
    final provider = info.provider ?? '';
    return ListView(
      key: const Key('pm-view'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        OpsColumns(
          children: [
            OpsCard(
              title: l['pay.pm.title'],
              children: [
                opsFact(context, l['pay.pm.mode'], l['pay.mode.${info.mode}']),
                opsFact(context, l['pay.pm.provider'], provider.isEmpty ? l['pay.pm.noProvider'] : provider),
                opsFact(context, l['pay.pm.commission'], percent(info.commissionBps)),
                const SizedBox(height: ZSpace.xs),
                if (info.mode == 'direct') ...[
                  Text(l['pay.subtitle']),
                  const SizedBox(height: ZSpace.xs),
                ],
                Text(l['pay.pm.readOnly'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: muted)),
              ],
            ),
            OpsCard(
              title: l['pay.pm.ready'],
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ZStatusBadge(
                    key: const Key('pm-ready'),
                    kind: info.onlineReady ? ZStatusKind.success : ZStatusKind.pending,
                    label: l[info.onlineReady ? 'pay.pm.isReady' : 'pay.pm.notReady'],
                  ),
                ),
                const SizedBox(height: ZSpace.xs),
                for (final b in info.blockers)
                  Padding(
                    key: Key('pm-blocker-$b'),
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.block, size: 18, color: muted),
                        const SizedBox(width: ZSpace.xs),
                        Expanded(child: Text(l['pay.blocker.$b'] == 'pay.blocker.$b' ? b : l['pay.blocker.$b'])),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
