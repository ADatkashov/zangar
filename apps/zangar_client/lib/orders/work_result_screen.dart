import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/checkout_widgets.dart' show CheckoutAppBar;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'order_photos.dart' show PhotoViewer, RemotePhoto, ViewerPhoto;
import 'orders_api.dart';
import 'orders_models.dart';
import 'scope.dart';

/// Work result (`127:103878`, agreed `127:104084`): the before/after photo report, the master's completion comment
/// when the server carries one (the `complete` event detail), and the quality confirmation with its checkbox.
/// Confirming runs the same server action as the history button; «Есть замечания» opens the dispute flow.
class WorkResultScreen extends StatefulWidget {
  const WorkResultScreen({super.key, required this.detail, required this.onConfirm, required this.onDispute});

  final OrderDetailData detail;

  /// Confirms completion on the server (owned by the history screen: reload + snackbar).
  final Future<void> Function() onConfirm;

  /// Opens the dispute flow for this order.
  final VoidCallback onDispute;

  @override
  State<WorkResultScreen> createState() => _WorkResultScreenState();
}

class _WorkResultScreenState extends State<WorkResultScreen> {
  bool _agree = false;
  bool _busy = false;

  Future<void> _confirm() async {
    if (_busy || !_agree) return;
    setState(() => _busy = true);
    await widget.onConfirm();
    if (mounted) Navigator.of(context).pop();
  }

  String _kindLabel(Strings s, String kind) => switch (kind) {
        'before' => s['orHBefore'],
        'after' => s['orHAfter'],
        'evidence' => s['orHDuring'],
        _ => kind,
      };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final detail = widget.detail;
    final comment = detail.events.where((e) => e.code == 'complete').lastOrNull?.detail?.trim();
    final price = detail.card.finalPrice;
    return Scaffold(
      backgroundColor: z.bg,
      body: Column(children: [
        CheckoutAppBar(title: s['workResultTitle']),
        Expanded(
          child: ListView(
            key: const Key('work-result'),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            children: [
              ZV31SectionHeader(title: s['workPhotosTitle']),
              _photos(s, OrdersScope.of(context).api),
              if (comment != null && comment.isNotEmpty && detail.master != null) ...[
                ZV31SectionHeader(title: s['workMasterComment']),
                Text(comment, style: ZV31Text.body.copyWith(color: z.ink)),
              ],
              ZV31SectionHeader(title: s['workConfirmTitle']),
              if (detail.master != null || price != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Column(children: [
                      if (detail.master case final master?) ZV31SummaryLine(label: s['workMaster'], value: master.name),
                      if (price != null) ZV31SummaryLine(label: s['workAgreedSum'], value: formatPrice(price - detail.card.discountTenge), total: true),
                    ]),
                  ),
                ),
              const SizedBox(height: 8),
              ZV31ChoiceRow(key: const Key('work-agree'), title: s['workAgree'], selected: _agree, onTap: () => setState(() => _agree = !_agree)),
            ],
          ),
        ),
        ZV31ActionBar(
          primary: ZV31Button(key: const Key('work-confirm'), label: s['orHConfirm'], loading: _busy, onPressed: !_agree ? null : _confirm),
          secondary: ZV31Button(key: const Key('work-dispute'), label: s['workRemarks'], style: ZV31ButtonStyle.text, medium: true, onPressed: widget.onDispute),
        ),
      ]),
    );
  }

  /// Before and after side by side as the frame draws them; any other set wraps in the same tiles.
  Widget _photos(Strings s, OrdersApi api) {
    final z = ZV31.of(context);
    final photos = widget.detail.photos;
    final before = [for (final p in photos) if (p.kind == 'before') p];
    final after = [for (final p in photos) if (p.kind == 'after') p];
    final evidence = [for (final p in photos) if (p.kind != 'before' && p.kind != 'after') p];
    final all = [...before, ...after, ...evidence];
    if (all.isEmpty) return Text(s['orHPhotosEmpty'], style: ZV31Text.body.copyWith(color: z.inkMuted));

    Widget tile(OrderPhotoRef p) => Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
          Semantics(
            button: true,
            label: _kindLabel(s, p.kind),
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (_) => PhotoViewer(
                    photos: [for (final q in all) ViewerPhoto(id: 'work-${q.id}', caption: _kindLabel(s, q.kind), load: () => api.workPhotoUrl(widget.detail.card.id, q.id))],
                    start: all.indexOf(p),
                  ),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(z.radiusThumb),
                child: AspectRatio(aspectRatio: 1.33, child: RemotePhoto(cacheKey: 'work-${p.id}', load: () => api.workPhotoUrl(widget.detail.card.id, p.id))),
              ),
            ),
          ),
          ExcludeSemantics(child: Text(_kindLabel(s, p.kind), style: ZV31Text.caption.copyWith(color: z.inkMuted))),
        ]);

    final shown = before.isNotEmpty && after.isNotEmpty ? [before.first, after.first] : all;
    return LayoutBuilder(
      builder: (context, box) => Wrap(spacing: 10, runSpacing: 10, children: [for (final p in shown) SizedBox(width: (box.maxWidth - 10) / 2, child: tile(p))]),
    );
  }
}
