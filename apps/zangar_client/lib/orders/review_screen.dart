import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/checkout_common.dart' show networkImage;
import '../checkout/photo_io.dart';
import '../checkout/scope.dart';
import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import 'orders_models.dart';
import 'orders_widgets.dart';
import 'review_controller.dart';
import 'scope.dart';
import '../ui/unsaved_guard.dart';

/// Screen №10 "Оцените мастера".
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.orderId});
  final String orderId;
  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  ReviewController? _c;
  final _comment = TextEditingController();
  OrderDetailData? _detail;
  bool _loadFailed = false;
  String? _problem;
  bool _sentView = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c == null) {
      final api = OrdersScope.of(context).api;
      final co = CheckoutScope.of(context);
      _c = ReviewController(api, widget.orderId, picker: co.picker, uploader: co.uploader);
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    setState(() => _loadFailed = false);
    try {
      final d = await OrdersScope.of(context).api.orderDetail(widget.orderId, lang: Strings.of(context).lang);
      if (mounted) setState(() => _detail = d);
    } on Object {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    _comment.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    final s = Strings.of(context);
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(key: const Key('review-photo-gallery'), leading: const Icon(Icons.photo_library_outlined), title: Text(s['rvFromGallery']), onTap: () => Navigator.pop(ctx, PhotoSource.gallery)),
          ListTile(key: const Key('review-photo-camera'), leading: const Icon(Icons.photo_camera_outlined), title: Text(s['rvFromCamera']), onTap: () => Navigator.pop(ctx, PhotoSource.camera)),
        ]),
      ),
    );
    if (source != null) await _c!.addPhoto(source);
  }

  Future<void> _send() async {
    final c = _c!;
    final r = await c.submit();
    if (!mounted) return;
    setState(() {
      _problem = switch (r) {
        ReviewSend.ratingRequired => 'rvRatingRequired',
        ReviewSend.photosBusy => 'rvPhotosWait',
        ReviewSend.photosFailed => 'rvPhotoFailed',
        ReviewSend.tooLong => 'rvCommentTooLong',
        ReviewSend.already => 'rvAlready',
        ReviewSend.notAllowed => 'rvNotAllowed',
        ReviewSend.failed => 'rvSendFailed',
        _ => null,
      };
      _sentView = r == ReviewSend.sent;
    });
    if (r == ReviewSend.sent) {
      OrdersScope.of(context).controller.invalidate();
      announce(context, Strings.of(context)['rvSentTitle']);
    }
    if (r == ReviewSend.already) unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final ctl = _c!;
    return UnsavedChangesGuard(listenable: Listenable.merge([ctl, _comment]), dirty: () => !_sentView && (ctl.rating > 0 || _comment.text.isNotEmpty), child: Scaffold(
      key: const Key('review-screen'),
      backgroundColor: c.page,
      resizeToAvoidBottomInset: true,
      body: LayoutBuilder(builder: (context, box) {
        return ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth),
          child: Builder(builder: (context) {
            final d = _detail;
            return SafeArea(
              bottom: false,
              child: ListenableBuilder(
                listenable: ctl,
                builder: (context, _) {
                  final blocked = d != null && (d.review != null || !d.actions.review) && !_sentView;
                  return Column(children: [
                    ZCheckoutHeader(title: s['rvTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                    Expanded(
                      child: _sentView
                          ? _Sent(review: ctl.result!, onDone: () => Navigator.of(context).popUntil((r) => r.isFirst))
                          : _loadFailed && d == null
                              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(s['orHLoadFailed']), TextButton(onPressed: _load, child: Text(s['retry']))]))
                              : d == null
                                  ? const Center(child: CircularProgressIndicator())
                                  : blocked
                                      ? _Blocked(existing: d.review, notAllowed: d.review == null)
                                      : _form(context, d, ctl),
                    ),
                    if (d != null && !blocked && !_sentView)
                      ZCheckoutBar(label: ctl.sending ? s['rvSending'] : s['rvSend'], busy: ctl.sending, onPressed: ctl.sending ? null : _send),
                  ]);
                },
              ),
            );
          }),
        );
      }),
    ));
  }

  Widget _form(BuildContext context, OrderDetailData d, ReviewController ctl) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final m = d.master;
    final img = networkImage(m?.photoUrl, cacheKey: 'master-${m?.name}');
    Widget note(String key) => Padding(padding: EdgeInsets.fromLTRB(u(45), u(12), u(45), 0), child: Text(s[key], key: Key('review-note-$key'), style: zHomeText(size: u(26), color: refDangerSoft, height: 1.3)));
    final notice = ctl.notice;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(top: u(20), bottom: u(60)),
      children: [
        if (m != null)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: u(40)),
            child: Container(
              key: const Key('review-master'),
              padding: EdgeInsets.all(u(28)),
              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(40)), border: Border.all(color: c.cardBorder)),
              child: Row(children: [
                ClipOval(child: SizedBox(width: u(150), height: u(150), child: ColoredBox(color: c.tile, child: img ?? Icon(Icons.person_rounded, color: c.icon, size: u(80))))),
                SizedBox(width: u(28)),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: Text(m.name, style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.ink))),
                      if (m.verified) ...[SizedBox(width: u(10)), Icon(Icons.verified_rounded, key: const Key('review-verified'), color: c.accent, size: u(44), semanticLabel: s['rvVerified'])],
                    ]),
                    if (m.specialty != null) Text(m.specialty!, style: zHomeText(size: u(28), color: c.hint)),
                    SizedBox(height: u(6)),
                    Text(d.card.serviceTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(26), color: c.hint)),
                  ]),
                ),
              ]),
            ),
          ),
        SizedBox(height: u(28)),
        Center(child: Text(s['rvPrompt'], textAlign: TextAlign.center, style: zHomeText(size: u(40), weight: FontWeight.w800, color: c.ink))),
        SizedBox(height: u(14)),
        StarRating(value: ctl.rating, onChanged: ctl.setRating),
        SizedBox(height: u(8)),
        Center(
          child: Semantics(
            liveRegion: true,
            child: Text(ctl.rating == 0 ? s['rvTapStars'] : s['rvStar${ctl.rating}'], key: const Key('rating-text'), style: zHomeText(size: u(36), weight: FontWeight.w800, color: ctl.rating == 0 ? c.hint : c.accent)),
          ),
        ),
        if (_problem == 'rvRatingRequired') note('rvRatingRequired'),
        ZCheckoutSectionTitle(top: 22, s['rvComment'], hint: s['rvCommentOptional']),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: u(37)),
          child: ZCheckoutTextArea(controller: _comment, maxLength: maxReviewComment, hint: s['rvCommentHint'], onChanged: ctl.setComment),
        ),
        ZCheckoutSectionTitle(top: 22, s['rvAddPhoto'], hint: s['rvCommentOptional']),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: u(37)),
          child: Wrap(spacing: u(20), runSpacing: u(20), children: [
            for (final p in ctl.photos)
              ZPhotoTile(
                key: ValueKey('review-photo-${p.localId}'),
                image: Image.memory(p.bytes, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined)),
                uploading: p.state == ReviewPhotoState.uploading,
                failed: p.state == ReviewPhotoState.failed,
                onRemove: () => ctl.removePhoto(p),
                removeLabel: s['rvRemovePhoto'],
                onRetry: () => ctl.retryPhoto(p),
                retryLabel: s['rvRetryPhoto'],
              ),
            if (ctl.photos.length < maxReviewPhotos) ZAddPhotoTile(label: s['rvAddShort'], onTap: _addPhoto),
          ]),
        ),
        if (notice != null) Padding(padding: EdgeInsets.fromLTRB(u(45), u(12), u(45), 0), child: Text(s[notice].replaceAll('{n}', '$maxReviewPhotos'), key: const Key('review-photo-notice'), style: zHomeText(size: u(26), color: refDangerSoft))),
        if (_problem == 'rvPhotosWait' || _problem == 'rvPhotoFailed') note(_problem!),
        ZCheckoutSectionTitle(top: 22, s['rvCriteria']),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: u(37)),
          child: Wrap(spacing: u(16), runSpacing: u(16), children: [
            CheckChip(chipKey: const Key('crit-punctual'), label: s['rvCritPunctual'], value: ctl.punctual, onChanged: ctl.setPunctual),
            CheckChip(chipKey: const Key('crit-quality'), label: s['rvCritQuality'], value: ctl.quality, onChanged: ctl.setQuality),
            CheckChip(chipKey: const Key('crit-tidy'), label: s['rvCritTidy'], value: ctl.tidy, onChanged: ctl.setTidy),
          ]),
        ),
        if (_problem == 'rvSendFailed' || _problem == 'rvCommentTooLong' || _problem == 'rvAlready' || _problem == 'rvNotAllowed') note(_problem!),
      ],
    );
  }
}

class _Blocked extends StatelessWidget {
  const _Blocked({required this.existing, required this.notAllowed});
  final OrderReviewData? existing;
  final bool notAllowed;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(u(60)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(existing != null ? Icons.check_circle_outline_rounded : Icons.info_outline_rounded, color: c.accent, size: u(120)),
          SizedBox(height: u(20)),
          Text(existing != null ? s['rvAlready'] : s['rvNotAllowed'], key: const Key('review-blocked'), textAlign: TextAlign.center, style: zHomeText(size: u(36), weight: FontWeight.w800, color: c.ink, height: 1.3)),
          if (existing != null) ...[
            SizedBox(height: u(20)),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 1; i <= 5; i++) Icon(i <= existing!.rating ? Icons.star_rounded : Icons.star_outline_rounded, size: u(56), color: refStar)]),
          ],
        ]),
      ),
    );
  }
}

class _Sent extends StatelessWidget {
  const _Sent({required this.review, required this.onDone});
  final OrderReviewData review;
  final VoidCallback onDone;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return ListView(padding: EdgeInsets.all(u(60)), children: [
      SizedBox(height: u(40)),
      Center(child: ZSuccessBadge(size: 300)),
      SizedBox(height: u(30)),
      Text(s['rvSentTitle'], key: const Key('review-sent'), textAlign: TextAlign.center, style: zHomeText(size: u(52), weight: FontWeight.w800, color: c.ink)),
      SizedBox(height: u(14)),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 1; i <= 5; i++) Icon(i <= review.rating ? Icons.star_rounded : Icons.star_outline_rounded, size: u(60), color: refStar)]),
      SizedBox(height: u(14)),
      Text(review.published ? s['rvSentPublished'] : s['rvSentModeration'], key: const Key('review-sent-state'), textAlign: TextAlign.center, style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.accent)),
      SizedBox(height: u(10)),
      Text(s['rvSentBody'], textAlign: TextAlign.center, style: zHomeText(size: u(30), color: c.hint, height: 1.35)),
      SizedBox(height: u(50)),
      GradientPill(key: const Key('review-done'), label: s['rvBackToOrders'], onPressed: onDone),
    ]);
  }
}
