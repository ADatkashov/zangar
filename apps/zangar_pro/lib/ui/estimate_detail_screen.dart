import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'estimate_parts.dart';
import 'estimate_unit.dart';
import 'job_estimate_banner.dart';
import 'pro_chrome.dart';
import 'pro_kit.dart';
import 'strings.dart';

/// V3.1 «Смета»: status, amount, what the customer's answer means, works and materials, and the positions behind
/// one row. Actions follow the status: withdraw (after a question), back to the job, or a new estimate.
class EstimateDetailScreen extends StatefulWidget {
  const EstimateDetailScreen({super.key, required this.estimate, required this.job, this.onWithdraw, this.onRevise});
  final Estimate estimate;
  final Job job;
  final Future<void> Function()? onWithdraw;

  /// Opens the editor for a new estimate after a rejection.
  final VoidCallback? onRevise;

  @override
  State<EstimateDetailScreen> createState() => _EstimateDetailScreenState();
}

class _EstimateDetailScreenState extends State<EstimateDetailScreen> {
  bool _open = false;

  int _subtotal(EstimateLineKind kind) =>
      widget.estimate.lines.where((l) => l.kind == kind).fold(0, (a, l) => a + l.totalTenge);

  Future<void> _withdraw() async {
    final nav = Navigator.of(context);
    if (!await confirmWithdrawEstimate(context)) return;
    await widget.onWithdraw!();
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final e = widget.estimate;
    final (tone, tag) = switch (e.status) {
      EstimateStatus.proposed => (ZV31Tone.warning, s['estPendingPill']),
      EstimateStatus.approved => (ZV31Tone.success, s['estTagApproved']),
      EstimateStatus.rejected => (ZV31Tone.danger, s['estTagRejected']),
      EstimateStatus.withdrawn => (ZV31Tone.neutral, s['estTagWithdrawn']),
    };
    return DockedScaffold(
      listKey: const Key('estimate-detail'),
      appBar: proV31BackAppBar(context, e.kind == EstimateKind.extra ? s['kindExtra'] : s['estimateTitle']),
      actions: _actions(s),
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: ZV31StatusTag(tag, tone: tone)),
        const SizedBox(height: 10),
        BigAmount(ProKit.money(e.amountTenge), key: const Key('estimate-detail-total'), size: ZV31Text.display.fontSize!),
        const SizedBox(height: 10),
        JobEstimateBanner(estimate: e),
        const SizedBox(height: 8),
        if (e.lines.any((l) => l.kind == EstimateLineKind.service))
          AmountRow(s['subtotalWorks'], ProKit.money(_subtotal(EstimateLineKind.service))),
        if (e.lines.any((l) => l.kind == EstimateLineKind.material))
          AmountRow(s['subtotalMaterials'], ProKit.money(_subtotal(EstimateLineKind.material))),
        const SizedBox(height: 8),
        ZV31ListRow(
          key: const Key('estimate-detail-items'),
          icon: ZV31Glyph.clipboard,
          title: s['estComposition'],
          subtitle: e.lines.isEmpty ? e.title : s['estItemsCount'].replaceAll('{n}', '${e.lines.length}'),
          onTap: () => setState(() => _open = !_open),
        ),
        if (_open) ...[
          Text(e.title, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
          if (e.note != null && e.note!.isNotEmpty) Text(e.note!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          for (final l in e.lines)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.title, style: ZV31Text.body.copyWith(color: z.ink)),
                  AmountRow('${l.qty} ${unitLabel(s, l.unit)} × ${ProKit.money(l.unitPriceTenge)}', ProKit.money(l.totalTenge)),
                ],
              ),
            ),
        ],
      ],
    );
  }

  List<Widget> _actions(Strings s) {
    void back() => Navigator.of(context).maybePop();
    return switch (widget.estimate.status) {
      EstimateStatus.proposed when widget.onWithdraw != null => [
        OutlinedButton(key: const Key('estimate-detail-cancel'), onPressed: _withdraw, child: Text(s['estCancel'])),
      ],
      EstimateStatus.approved => [
        FilledButton(key: const Key('estimate-detail-back'), onPressed: back, child: Text(s['estToJob'])),
      ],
      EstimateStatus.rejected when widget.onRevise != null => [
        FilledButton(key: const Key('estimate-detail-revise'), onPressed: widget.onRevise, child: Text(s['newEstimateAfterReject'])),
        TextButton(key: const Key('estimate-detail-back'), onPressed: back, child: Text(s['estToJob'])),
      ],
      _ => const [],
    };
  }
}

/// «Отозвать смету?»: true when the specialist confirms.
Future<bool> confirmWithdrawEstimate(BuildContext context) async {
  final s = Strings.of(context);
  final yes = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      key: const Key('withdraw-dialog'),
      title: Text(s['estWithdrawTitle']),
      content: Text(s['estWithdrawBody']),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              key: const Key('withdraw-confirm'),
              style: softButton(c, danger: true),
              onPressed: () => Navigator.of(c).pop(true),
              child: Text(s['withdraw']),
            ),
            TextButton(key: const Key('withdraw-back'), onPressed: () => Navigator.of(c).pop(false), child: Text(s['estDialogBack'])),
          ],
        ),
      ],
    ),
  );
  return yes ?? false;
}
