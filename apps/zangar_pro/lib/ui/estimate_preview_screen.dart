import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'pro_kit.dart';
import 'strings.dart';
import 'estimate_unit.dart';

/// Ref 41: preliminary estimate preview before sending - order facts (client,
/// address, date), the works/materials composition with subtotals and the
/// grand total, and the preliminary-estimate note. Performs the propose call
/// itself and pops true on success, like the editor's direct send. Line
/// descriptions and the ref-42 send channels (chat/SMS/email, PDF) have no
/// contract fields and are not invented here.
class EstimatePreviewScreen extends StatefulWidget {
  const EstimatePreviewScreen({
    super.key,
    required this.api,
    required this.job,
    required this.kind,
    required this.title,
    required this.note,
    required this.lines,
    this.onCall,
    this.onDirections,
  });

  final JobsApi api;
  final Job job;
  final EstimateKind kind;
  final String title;
  final String note;
  final List<EstimateLine> lines;
  final VoidCallback? onCall;
  final Future<void> Function()? onDirections;

  @override
  State<EstimatePreviewScreen> createState() => EstimatePreviewScreenState();
}

class EstimatePreviewScreenState extends State<EstimatePreviewScreen> {
  bool _busy = false;
  String? _error;

  int get _total => widget.lines.fold(0, (a, l) => a + l.totalTenge);

  int _subtotal(EstimateLineKind k) =>
      widget.lines.where((l) => l.kind == k).fold(0, (a, l) => a + l.totalTenge);

  Future<void> _send() async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.propose(
        widget.job.id,
        kind: widget.kind,
        title: widget.title,
        amountTenge: _total,
        note: widget.note,
        lines: widget.lines,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on JobsApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.amountMismatch
            ? s['amountInvalid']
            : e.estimatePending
            ? s['priceExists']
            : s['priceFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = s['priceFailed'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final job = widget.job;
    final orderTitle = job.orderNumber == null ? job.serviceTitle : s['orderNumberTitle'].replaceAll('{n}', job.orderNumber!);
    Widget tile(IconData icon, {bool grey = false}) {
      return Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: grey ? z.skeleton : ProPalette.tile(dark),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: grey ? z.muted : z.primary, size: 24),
      );
    }

    Widget actionTile(Key key, IconData icon, VoidCallback? onTap) {
      return InkWell(
        key: key,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: ProPalette.tile(dark),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: z.primary, size: 22),
        ),
      );
    }

    Widget fact(
      IconData icon,
      String label,
      String value, {
      Widget? trailing,
    }) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: z.skeleton,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: z.muted, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: t.bodySmall?.copyWith(color: z.muted)),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: z.ink,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: ZSpace.sm),
              trailing,
            ],
          ],
        ),
      );
    }

    return Scaffold(
      appBar: _previewAppBar(s['estimatePreviewTitle'], z.ink),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        children: [
          ZCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    tile(Icons.handyman_outlined),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            orderTitle,
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: z.ink,
                              height: 1.25,
                            ),
                          ),
                          Text(
                            job.serviceTitle,
                            style: t.bodyMedium?.copyWith(color: z.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: ZSpace.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: ProPalette.tile(dark),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        s['estimateTitle'],
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: z.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Divider(color: z.outline.withValues(alpha: 0.5)),
                if (job.customerName != null)
                  fact(
                    Icons.person_outline,
                    s['customer'],
                    job.customerName!,
                    trailing: widget.onCall == null
                        ? null
                        : actionTile(
                            const Key('est-preview-call'),
                            Icons.call_outlined,
                            widget.onCall,
                          ),
                  ),
                fact(
                  Icons.location_on_outlined,
                  s['addressShort'],
                  job.address,
                  trailing: widget.onDirections == null
                      ? null
                      : actionTile(
                          const Key('est-preview-route'),
                          Icons.near_me_outlined,
                          widget.onDirections,
                        ),
                ),
                fact(
                  Icons.calendar_today_outlined,
                  s['dateAndTime'],
                  '${weekdayShort(s.lang, job.slot.weekday)}, '
                  '${formatDayLong(s.lang, job.slot)} · '
                  '${formatTimeRange(job.slot, job.slotEnd)}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            s['estimatePreviewLinesTitle'],
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: z.ink,
              height: 1.25,
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          ZCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(
              children: [
                for (var i = 0; i < widget.lines.length; i++) ...[
                  if (i > 0)
                    Divider(height: 8, color: z.outline.withValues(alpha: 0.5)),
                  Padding(
                    padding: EdgeInsets.zero,
                    child: Row(
                      children: [
                        tile(
                          widget.lines[i].kind == EstimateLineKind.service
                              ? Icons.handyman_outlined
                              : Icons.layers_outlined,
                          grey: true,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            widget.lines[i].title,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: z.ink,
                              height: 1.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: ZSpace.sm),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${widget.lines[i].qty} ${unitLabel(s, widget.lines[i].unit)}',
                              style: t.bodySmall?.copyWith(color: z.muted),
                            ),
                            Text(
                              ProKit.money(widget.lines[i].totalTenge),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: z.ink,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: ProPalette.tile(dark),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                for (final kind in EstimateLineKind.values)
                  if (widget.lines.any((l) => l.kind == kind))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              kind == EstimateLineKind.service
                                  ? s['estimatePreviewWorks']
                                  : s['subtotalMaterials'],
                              style: t.bodyMedium,
                            ),
                          ),
                          Text(
                            ProKit.money(_subtotal(kind)),
                            style: t.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                Divider(color: z.outline.withValues(alpha: 0.6)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        s['estGrandTotal'],
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: z.ink,
                        ),
                      ),
                    ),
                    Text(
                      ProKit.money(_total),
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: z.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _PreviewNote(s['estimatePreviewNote']),
          if (_error != null) ...[
            const SizedBox(height: ZSpace.md),
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                key: const Key('est-preview-error'),
                style: t.bodyMedium?.copyWith(
                  color: z.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            key: const Key('est-preview-send'),
            onPressed: _busy ? null : _send,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              backgroundColor: const Color(0xFF4C32BF),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: t.labelLarge?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    _busy ? '…' : s['estSendApproval'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.chevron_right, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

AppBar _previewAppBar(String title, Color ink) => AppBar(
  toolbarHeight: 58,
  title: Text(
    title,
    maxLines: 2,
    style: TextStyle(fontFamily: 'Manrope', fontSize: 19, fontWeight: FontWeight.w700, color: ink, height: 1.15),
  ),
);

/// Disclaimer card under the totals.
class _PreviewNote extends StatelessWidget {
  const _PreviewNote(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return ZCard(
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: z.muted, size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: z.muted))),
        ],
      ),
    );
  }
}
