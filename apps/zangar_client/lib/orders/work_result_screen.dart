import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort, formatTime;
import 'order_photos.dart' show PhotoViewer, RemotePhoto, ViewerPhoto;
import 'order_sheets.dart' show LavenderPill, OrderServiceSummaryCard;
import 'scope.dart';
import 'orders_api.dart';
import 'orders_models.dart';
import 'orders_widgets.dart' show GradientPill;
import '../ui/ref_colors.dart';

/// Work result (ref 13, full page): service card, before/after photo report, the
/// master's completion comment when the server carries one (the `complete` event
/// detail), and the quality confirmation with its checkbox. Confirming runs the same
/// server action as the history button; «Есть замечания» opens the dispute flow.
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

  String _whenLabel(Strings s, DateTime at) {
    final now = CityTime.now();
    final day = DateTime(at.year, at.month, at.day);
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) return '${s['coToday']}, ${formatTime(at)}';
    return '${formatDayShort(s.lang, at)}, ${formatTime(at)}';
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final detail = widget.detail;
    final api = OrdersScope.of(context).api;
    final completeEvent = detail.events.where((e) => e.code == 'complete').lastOrNull;
    final comment = completeEvent?.detail?.trim();
    final hasComment = comment != null && comment.isNotEmpty && detail.master != null;
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          return ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(builder: (context) {
              final u = context.hpx;
              return Column(
                children: [
                  ZCheckoutHeader(title: s['workResultTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                  Expanded(
                    child: ListView(
                      key: const Key('work-result'),
                      padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(32)),
                      children: [
                        OrderServiceSummaryCard(order: detail.card),
                        SizedBox(height: u(28)),
                        _photosCard(s, api),
                        if (hasComment) ...[
                          SizedBox(height: u(28)),
                          _commentCard(s, comment, completeEvent!.at),
                        ],
                        SizedBox(height: u(28)),
                        Container(
                          padding: EdgeInsets.all(u(30)),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(u(32)),
                            border: Border.all(color: c.cardBorder, width: 1.2),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s['workConfirmTitle'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
                              SizedBox(height: u(22)),
                              Semantics(
                                button: true,
                                toggled: _agree,
                                label: s['workAgree'],
                                child: InkWell(
                                  key: const Key('work-agree'),
                                  borderRadius: BorderRadius.circular(u(20)),
                                  onTap: () => setState(() => _agree = !_agree),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: u(56),
                                        height: u(56),
                                        decoration: BoxDecoration(
                                          color: _agree ? c.accent : null,
                                          borderRadius: BorderRadius.circular(u(16)),
                                          border: Border.all(color: _agree ? c.accent : c.hint, width: 2.5),
                                        ),
                                        child: _agree ? Icon(Icons.check_rounded, size: u(38), color: Colors.white) : null,
                                      ),
                                      SizedBox(width: u(22)),
                                      Expanded(child: Text(s['workAgree'], style: zHomeText(size: u(30), color: c.ink, height: 1.35))),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(28)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          GradientPill(key: const Key('work-confirm'), label: s['orHConfirm'], busy: _busy, onPressed: _busy || !_agree ? null : _confirm),
                          SizedBox(height: u(20)),
                          LavenderPill(key: const Key('work-dispute'), label: s['workRemarks'], onPressed: widget.onDispute),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }),
          );
        }),
      ),
    );
  }

  Widget _photosCard(Strings s, OrdersApi api) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final photos = widget.detail.photos;
    final before = [for (final p in photos) if (p.kind == 'before') p];
    final after = [for (final p in photos) if (p.kind == 'after') p];
    final evidence = [for (final p in photos) if (p.kind != 'before' && p.kind != 'after') p];
    final all = [...before, ...after, ...evidence];

    Widget tile(OrderPhotoRef p) {
      final kind = p.kind;
      final index = all.indexOf(p);
      return Semantics(
        button: true,
        label: _kindLabel(s, kind),
        child: InkWell(
          borderRadius: BorderRadius.circular(u(28)),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              fullscreenDialog: true,
              builder: (_) => PhotoViewer(
                photos: [for (final q in all) ViewerPhoto(id: 'work-${q.id}', caption: _kindLabel(s, q.kind), load: () => api.workPhotoUrl(widget.detail.card.id, q.id))],
                start: index,
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(u(28)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                RemotePhoto(cacheKey: 'work-${p.id}', load: () => api.workPhotoUrl(widget.detail.card.id, p.id)),
                Positioned(
                  top: u(14),
                  right: u(14),
                  child: Container(
                    width: u(56),
                    height: u(56),
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: Icon(Icons.open_in_full_rounded, size: u(32), color: c.ink),
                  ),
                ),
                Positioned(
                  left: u(18),
                  bottom: u(18),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(10)),
                    decoration: BoxDecoration(color: kind == 'after' ? c.accent : Colors.black54, borderRadius: BorderRadius.circular(u(40))),
                    child: Text(_kindLabel(s, kind), style: zHomeText(size: u(26), weight: FontWeight.w800, color: kind == 'after' ? onAccent(context) : Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(u(30)),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(32)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['workPhotosTitle'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
          SizedBox(height: u(22)),
          if (all.isEmpty)
            Text(s['orHPhotosEmpty'], style: zHomeText(size: u(28), color: c.hint, height: 1.35))
          else if (before.isNotEmpty && after.isNotEmpty)
            Row(
              children: [
                Expanded(child: AspectRatio(aspectRatio: 1.25, child: tile(before.first))),
                SizedBox(width: u(18)),
                Expanded(child: AspectRatio(aspectRatio: 1.25, child: tile(after.first))),
              ],
            )
          else
            Wrap(
              spacing: u(18),
              runSpacing: u(18),
              children: [for (final p in all) SizedBox(width: u(320), child: AspectRatio(aspectRatio: 1.25, child: tile(p)))],
            ),
        ],
      ),
    );
  }

  Widget _commentCard(Strings s, String comment, DateTime at) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final master = widget.detail.master!;
    final initials = master.name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
    return Container(
      padding: EdgeInsets.all(u(30)),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(32)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['workMasterComment'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
          SizedBox(height: u(22)),
          Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: u(96),
                  height: u(96),
                  child: master.photoUrl == null
                      ? ColoredBox(color: c.tile, child: Center(child: Text(initials, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.accent))))
                      : CachedNetworkImage(imageUrl: master.photoUrl!, fit: BoxFit.cover, errorWidget: (_, _, _) => ColoredBox(color: c.tile, child: Center(child: Text(initials, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.accent))))),
                ),
              ),
              SizedBox(width: u(22)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(master.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink)),
                    SizedBox(height: u(4)),
                    Text(_whenLabel(s, at), style: zHomeText(size: u(27), color: c.hint)),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: u(22)),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(u(28)),
            decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(28))),
            child: Text(comment, style: zHomeText(size: u(29), color: c.ink, height: 1.4)),
          ),
        ],
      ),
    );
  }
}
