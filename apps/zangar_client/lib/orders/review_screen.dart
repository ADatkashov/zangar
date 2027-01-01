import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountGlyph;
import '../checkout/checkout_common.dart' show networkImage;
import '../checkout/checkout_widgets.dart' show CheckoutAppBar;
import '../checkout/photo_io.dart';
import '../checkout/scope.dart';
import '../ui/strings.dart';
import 'order_parts.dart';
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
      builder: (ctx) {
        Widget row(String key, IconData icon, String label, PhotoSource source) => ZV31ListRow(
              key: Key(key),
              leading: AccountGlyph(icon: icon, color: ZV31.of(ctx).ink),
              title: label,
              onTap: () => Navigator.pop(ctx, source),
            );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              row('review-photo-gallery', Icons.photo_library_outlined, s['rvFromGallery'], PhotoSource.gallery),
              row('review-photo-camera', Icons.photo_camera_outlined, s['rvFromCamera'], PhotoSource.camera),
            ]),
          ),
        );
      },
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
        ReviewSend.blocked => 'accountBlocked',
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
    final ctl = _c!;
    return UnsavedChangesGuard(listenable: Listenable.merge([ctl, _comment]), dirty: () => !_sentView && (ctl.rating > 0 || _comment.text.isNotEmpty), child: Scaffold(
      key: const Key('review-screen'),
      backgroundColor: ZV31.of(context).bg,
      resizeToAvoidBottomInset: true,
      body: ListenableBuilder(
        listenable: ctl,
        builder: (context, _) {
          final d = _detail;
          final blocked = d != null && (d.review != null || !d.actions.review) && !_sentView;
          return Column(children: [
            CheckoutAppBar(title: s['rvTitle']),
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
              ZV31ActionBar(
                primary: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
                  // Why the send did not happen stays next to the button, whatever the scroll position.
                  if (_problem case final problem? when problem != 'rvRatingRequired') _note(context, problem),
                  GradientPill(key: const Key('checkout-next'), label: ctl.sending ? s['rvSending'] : s['rvSend'], busy: ctl.sending, onPressed: ctl.sending ? null : _send),
                ]),
              ),
          ]);
        },
      ),
    ));
  }

  Widget _note(BuildContext context, String key) => Text(Strings.of(context)[key], key: Key('review-note-$key'), style: ZV31Text.caption.copyWith(color: ZV31.of(context).dangerFg));

  Widget _form(BuildContext context, OrderDetailData d, ReviewController ctl) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final m = d.master;
    final notice = ctl.notice;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        if (m != null)
          Row(key: const Key('review-master'), children: [
            _Face(name: m.name, photoUrl: m.photoUrl),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(m.name, style: ZV31Text.subtitle.copyWith(color: z.ink))),
                  if (m.verified) ...[const SizedBox(width: 6), Icon(Icons.verified_rounded, key: const Key('review-verified'), color: z.primary, size: 18, semanticLabel: s['rvVerified'])],
                ]),
                Text([m.specialty, d.card.serviceTitle].nonNulls.join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ]),
            ),
          ]),
        const SizedBox(height: 20),
        Text(s['rvPrompt'], style: ZV31Text.headline.copyWith(color: z.ink)),
        const SizedBox(height: 8),
        ZV31RatingInput(value: ctl.rating, onChanged: ctl.setRating, labelFor: (n) => '${s['rvStarLabel'].replaceAll('{n}', '$n')}, ${s['rvStar$n']}'),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(ctl.rating == 0 ? s['rvTapStars'] : s['rvStar${ctl.rating}'], key: const Key('rating-text'), style: ZV31Text.subtitle.copyWith(color: ctl.rating == 0 ? z.inkMuted : z.onPrimarySoft)),
        ),
        if (_problem == 'rvRatingRequired') _note(context, 'rvRatingRequired'),
        const SizedBox(height: 12),
        Semantics(header: true, child: Text(s['rvCriteria'], style: ZV31Text.label.copyWith(color: z.ink))),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 8, children: [
          CheckChip(chipKey: const Key('crit-punctual'), label: s['rvCritPunctual'], value: ctl.punctual, onChanged: ctl.setPunctual),
          CheckChip(chipKey: const Key('crit-quality'), label: s['rvCritQuality'], value: ctl.quality, onChanged: ctl.setQuality),
          CheckChip(chipKey: const Key('crit-tidy'), label: s['rvCritTidy'], value: ctl.tidy, onChanged: ctl.setTidy),
        ]),
        const SizedBox(height: 16),
        Text('${s['rvComment']} ${s['rvCommentOptional']}', style: ZV31Text.label.copyWith(color: z.inkMuted)),
        const SizedBox(height: 6),
        TextField(
          key: const Key('checkout-description'),
          controller: _comment,
          maxLength: maxReviewComment,
          maxLines: 5,
          minLines: 2,
          textCapitalization: TextCapitalization.sentences,
          onChanged: ctl.setComment,
          style: ZV31Text.body.copyWith(color: z.ink),
          decoration: InputDecoration(hintText: s['rvCommentHint'], hintMaxLines: 3, hintStyle: ZV31Text.body.copyWith(color: z.inkMuted)),
        ),
        const SizedBox(height: 8),
        if (ctl.photos.isNotEmpty)
          Wrap(spacing: 10, runSpacing: 10, children: [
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
          ]),
        if (ctl.photos.length < maxReviewPhotos)
          ZV31ListRow(
            key: const Key('add-photo'),
            leading: AccountGlyph(icon: Icons.photo_camera_outlined, color: z.ink),
            title: s['rvAddPhoto'],
            subtitle: s['rvPhotoUpTo'].replaceAll('{n}', '$maxReviewPhotos'),
            onTap: _addPhoto,
          ),
        if (notice != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(s[notice].replaceAll('{n}', '$maxReviewPhotos'), key: const Key('review-photo-notice'), style: ZV31Text.caption.copyWith(color: z.dangerFg))),
      ],
    );
  }
}

/// The master's photo, or initials when there is none.
class _Face extends StatelessWidget {
  const _Face({required this.name, required this.photoUrl});
  final String name;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final img = networkImage(photoUrl, cacheKey: 'master-$name');
    return img == null ? OrderAvatar(name: name) : ClipOval(child: SizedBox(width: 40, height: 40, child: img));
  }
}

class _Blocked extends StatelessWidget {
  const _Blocked({required this.existing, required this.notAllowed});
  final OrderReviewData? existing;
  final bool notAllowed;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return OrderResult(
      title: existing != null ? s['rvAlready'] : s['rvNotAllowed'],
      titleKey: const Key('review-blocked'),
      children: [if (existing != null) Padding(padding: const EdgeInsets.only(top: 12), child: _Stars(existing!.rating))],
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars(this.rating);
  final int rating;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++) Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded, size: 28, color: ZV31.of(context).accent),
      ]);
}

class _Sent extends StatelessWidget {
  const _Sent({required this.review, required this.onDone});
  final OrderReviewData review;
  final VoidCallback onDone;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Column(children: [
      Expanded(
        child: OrderResult(title: s['rvSentTitle'], titleKey: const Key('review-sent'), body: s['rvSentBody'], children: [
          const SizedBox(height: 12),
          _Stars(review.rating),
          const SizedBox(height: 8),
          Text(review.published ? s['rvSentPublished'] : s['rvSentModeration'], key: const Key('review-sent-state'), textAlign: TextAlign.center, style: ZV31Text.bodyStrong.copyWith(color: z.onPrimarySoft)),
        ]),
      ),
      ZV31ActionBar(primary: GradientPill(key: const Key('review-done'), label: s['rvBackToOrders'], onPressed: onDone)),
    ]);
  }
}
