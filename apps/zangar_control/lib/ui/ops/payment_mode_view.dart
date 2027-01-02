import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../localization/loc.dart';
import '../wired/failure.dart';
import '../finance_v31.dart';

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
    final z = ZV31.of(context);
    final provider = info.provider ?? '';
    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 16,
        children: [
          Text(label, style: ZV31Text.body.copyWith(color: z.inkMuted)),
          Text(value, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
        ],
      ),
    );
    Widget blocker(String b, String title) => Padding(
      key: Key('pm-blocker-$b'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
            child: Icon(Icons.block, size: 18, color: z.ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
          ),
        ],
      ),
    );
    return ListView(
      key: const Key('pm-view'),
      padding: EdgeInsets.all(v31Gutter(context)),
      children: [
        Align(
          alignment: AlignmentDirectional.topStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: V31Card(
              title: l['pay.pm.title'],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  fact(l['pay.pm.mode'], l['pay.mode.${info.mode}']),
                  fact(l['pay.pm.provider'], provider.isEmpty ? l['pay.pm.noProvider'] : provider),
                  fact(l['pay.pm.commission'], percent(info.commissionBps)),
                  const SizedBox(height: 8),
                  Text(l['pay.pm.ready'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ZV31StatusTag(
                      key: const Key('pm-ready'),
                      l[info.onlineReady ? 'pay.pm.isReady' : 'pay.pm.notReady'],
                      tone: info.onlineReady ? ZV31Tone.success : ZV31Tone.warning,
                    ),
                  ),
                  for (final b in info.blockers)
                    blocker(b, l['pay.blocker.$b'] == 'pay.blocker.$b' ? b : l['pay.blocker.$b']),
                  const SizedBox(height: 8),
                  if (info.mode == 'direct') ...[V31Note(l['pay.subtitle']), const SizedBox(height: 4)],
                  V31Note(l['pay.pm.readOnly']),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
