import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../service_details/share.dart';
import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';
import 'booking_bar.dart';
import 'booking_draft.dart';
import 'salon_about.dart';
import 'salon_header.dart';
import 'salon_tabs.dart';
import 'time_screen.dart';

/// A salon: gallery, facts, tabs and the chosen services with a docked total.
class SalonScreen extends StatefulWidget {
  const SalonScreen({super.key, required this.store, required this.salonId});
  final BeautyStore store;
  final String salonId;

  @override
  State<SalonScreen> createState() => _SalonScreenState();
}

class _SalonScreenState extends State<SalonScreen> {
  SalonDetail? _detail;
  BeautyException? _error;
  PublicReviewPage? _reviews;
  bool _reviewsFailed = false;
  int _reviewPage = 0;
  SalonTab _tab = SalonTab.services;
  BookingDraft _draft = const BookingDraft();
  String _lang = '';

  /// Masters who can take every chosen service, as the server says; null until it has.
  Set<String>? _able;
  int _ableSeq = 0;

  Future<void> _loadAble() async {
    final seq = ++_ableSeq;
    final ids = _draft.ids;
    Set<String>? able;
    if (ids.isNotEmpty) {
      try {
        able = await widget.store.api.bookableMasters(widget.salonId, ids);
      } on BeautyException {
        // All masters stay offered; the slots answer for the chosen one is still authoritative.
      }
    }
    if (!mounted || seq != _ableSeq) return;
    setState(() {
      _able = able;
      final chosen = _draft.master;
      if (able != null && chosen != null && !able.contains(chosen.id)) _draft = _draft.withMaster(null);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Strings.of(context).lang;
    if (lang == _lang) return;
    _lang = lang;
    unawaited(_load());
    if (AuthGuard.isSignedIn(context) && widget.store.favoriteSalons == null) unawaited(widget.store.loadFavorites());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final detail = await widget.store.api.salon(widget.salonId, _lang);
      if (mounted) setState(() => _detail = detail);
    } on BeautyException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  bool _reviewsLoading = false;

  Future<void> _loadReviews({int page = 0}) async {
    if (_reviewsLoading) return;
    _reviewsLoading = true;
    setState(() => _reviewsFailed = false);
    try {
      final next = await widget.store.api.reviews(widget.salonId, _lang, page: page);
      if (!mounted) return;
      final before = page == 0 ? const <PublicReview>[] : _reviews!.items;
      setState(() {
        _reviewPage = page;
        _reviews = PublicReviewPage(next.average, next.total, [...before, ...next.items], next.hasNext);
      });
    } on BeautyException {
      if (mounted) setState(() => _reviewsFailed = true);
    } finally {
      _reviewsLoading = false;
    }
  }

  void _select(SalonTab tab) {
    setState(() => _tab = tab);
    if (tab == SalonTab.reviews && _reviews == null) unawaited(_loadReviews());
  }

  void _toggle(SalonOffer offer) {
    if (!_draft.has(offer) && _draft.services.length >= BookingDraft.maxServices) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['beMaxServices'])));
      return;
    }
    setState(() => _draft = _draft.toggle(offer));
    unawaited(_loadAble());
  }

  void _favorite() {
    final s = Strings.of(context);
    final salon = _detail!.salon;
    AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () async {
      final ok = await widget.store.setFavorite(salon, !widget.store.isFavorite(salon.id));
      if (!ok && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['beActionFailed'])));
    });
  }

  void _share(BuildContext origin) {
    final salon = _detail!.salon;
    unawaited(shareFrom(origin, null, [salon.name, ?salon.address].join('\n'), salon.name));
  }

  Future<void> _chooseTime() => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TimeScreen(store: widget.store, detail: _detail!, draft: _draft, onDraft: (d) {
          if (mounted) setState(() => _draft = d);
        }),
      ));

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final detail = _detail;
    return BeautyPage(
      bottom: (context) => detail == null || _draft.services.isEmpty
          ? null
          : BookingBar(
              price: priceText(s, _draft.price, from: _draft.priceFrom),
              meta: s['beTotal'].replaceAll('{n}', '${_draft.minutes}'),
              action: BeautyButton(key: const Key('booking-time'), label: s['beChooseTime'], onPressed: _chooseTime),
            ),
      builder: (context) => Column(children: [
        beautyAppBar(context, s['beSalon'], s['detailsBack']),
        Expanded(
          child: detail == null
              ? _pending(context)
              : ListenableBuilder(
                  listenable: widget.store,
                  builder: (context, _) => ListView(
                    key: const Key('salon-page'),
                    padding: EdgeInsets.zero,
                    children: [
                      SalonGallery(detail: detail),
                      SalonSummary(detail: detail, onReviews: () => _select(SalonTab.reviews)),
                      SalonTabBar(current: _tab, onSelected: _select),
                      const SizedBox(height: 8),
                      ..._content(context, detail),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
        ),
      ]),
    );
  }

  Widget _pending(BuildContext context) {
    final s = Strings.of(context);
    final error = _error;
    return ListView(padding: const EdgeInsets.all(20), children: [
      if (error == null)
        ZV31Skeleton(key: const Key('salon-loading'), label: s['beSalon'])
      else
        BeautyMessage(key: const Key('salon-error'), icon: Icons.cloud_off_rounded, title: error.offline ? errorText(s, error) : s['beLoadFailed'], action: s['retry'], onAction: _load),
    ]);
  }

  List<Widget> _content(BuildContext context, SalonDetail detail) {
    final s = Strings.of(context);
    switch (_tab) {
      case SalonTab.reviews:
        final page = _reviews;
        return [SalonReviewList(page: page, failed: _reviewsFailed, onRetry: _loadReviews, onMore: page?.hasNext == true ? () => _loadReviews(page: _reviewPage + 1) : null)];
      case SalonTab.about:
        return [SalonAbout(detail: detail, favorite: widget.store.isFavorite(detail.salon.id), onFavorite: _favorite, onShare: _share)];
      case SalonTab.masters:
        return detail.masters.isEmpty
            ? [BeautyMessage(icon: Icons.person_outline_rounded, title: s['beNoMasters'])]
            : [
                MasterList(
                  masters: [for (final m in detail.masters) if (_able?.contains(m.id) ?? true) m],
                  selected: _draft.master?.id,
                  onSelected: (m) => setState(() => _draft = _draft.withMaster(m)),
                ),
              ];
      case SalonTab.services:
        return detail.services.isEmpty ? [BeautyMessage(icon: Icons.content_cut_rounded, title: s['beNoServices'])] : _services(context, detail);
    }
  }

  List<Widget> _services(BuildContext context, SalonDetail detail) {
    final s = Strings.of(context);
    final muted = ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted);
    return [
      for (final (i, o) in detail.services.indexed) ...[
        if (i > 0) const Divider(indent: 20, endIndent: 20),
        ServiceRow(offer: o, selected: _draft.has(o), onTap: () => _toggle(o)),
      ],
      if (detail.services.any((o) => o.priceFrom))
        Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 0), child: Text(s['beFromNote'], key: const Key('salon-from-note'), style: muted)),
      Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: BeautyNote(text: s['bePayNote'])),
    ];
  }
}
