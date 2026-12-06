import 'package:material_ui/material_ui.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/models.dart';
import '../booking/scope.dart';
import 'strings.dart';
import 'theme.dart';

/// Rating and reports for a COMPLETED order. Everything shown is what the server returned; nothing is stored locally.
class FeedbackSection extends StatefulWidget {
  const FeedbackSection({super.key, required this.bookingId});
  final String bookingId;

  @override
  State<FeedbackSection> createState() => _FeedbackSectionState();
}

class _FeedbackSectionState extends State<FeedbackSection> {
  OrderReview? _review;
  List<Dispute> _disputes = const [];
  bool _confirmed = false;
  bool _confirming = false;
  String? _confirmError;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final api = BookingScope.of(context).api;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final r = await api.review(widget.bookingId);
      final d = await api.disputes(widget.bookingId);
      final c = await api.completionConfirmed(widget.bookingId);
      if (!mounted) return;
      setState(() {
        _review = r;
        _disputes = d;
        _confirmed = c;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  /// One tap, one request (single-flight). A 409 means a report is open: the section reloads and shows the truth.
  Future<void> _confirm() async {
    if (_confirming) return;
    final api = BookingScope.of(context).api;
    final s = Strings.of(context);
    setState(() {
      _confirming = true;
      _confirmError = null;
    });
    try {
      await api.confirmCompletion(widget.bookingId);
      if (!mounted) return;
      setState(() {
        _confirming = false;
        _confirmed = true;
      });
    } on BookingApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _confirming = false;
        _confirmError = e.status == 409 ? null : s['fbConfirmFailed'];
      });
      if (e.status == 409) await _load();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _confirming = false;
        _confirmError = s['fbConfirmFailed'];
      });
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final c = ZangarColors.of(context);
    final hasOpen = _disputes.any((d) => d.status == DisputeStatus.open);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s['fbSection'], style: t.titleMedium),
      const SizedBox(height: ZSpace.sm),
      if (_loading)
        const Center(child: CircularProgressIndicator(key: Key('fb-loading')))
      else if (_failed) ...[
        Text(s['fbLoadFailed'], key: const Key('fb-load-failed'), style: t.bodyMedium?.copyWith(color: c.danger)),
        TextButton(key: const Key('fb-retry'), onPressed: _load, child: Text(s['fbRetry'])),
      ] else ...[
        if (_review == null)
          OutlinedButton(key: const Key('fb-rate'), onPressed: () => _open(RatingScreen(bookingId: widget.bookingId)), child: Text(s['fbRate']))
        else
          ZCard(
            key: const Key('fb-review'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s['fbYourReview'], style: t.bodyMedium?.copyWith(color: c.muted)),
              Text('${'★' * _review!.rating}${'☆' * (5 - _review!.rating)}', key: const Key('fb-review-stars'), style: t.titleMedium, semanticsLabel: '${_review!.rating} / 5'),
              if (_review!.comment != null && _review!.comment!.isNotEmpty) Text(_review!.comment!, style: t.bodyMedium),
            ]),
          ),
        const SizedBox(height: ZSpace.sm),
        if (_confirmed)
          Row(key: const Key('fb-confirmed'), children: [
            Icon(Icons.check_circle_outline, color: c.muted),
            const SizedBox(width: ZSpace.sm),
            Expanded(child: Text(s['fbConfirmed'], style: t.bodyMedium)),
          ])
        else if (!hasOpen) ...[
          FilledButton(key: const Key('fb-confirm'), onPressed: _confirming ? null : _confirm, child: Text(_confirming ? '…' : s['fbConfirm'])),
          if (_confirmError != null) Padding(padding: const EdgeInsets.only(top: ZSpace.xs), child: Text(_confirmError!, key: const Key('fb-confirm-error'), style: t.bodyMedium?.copyWith(color: c.danger))),
        ],
        for (final d in _disputes)
          Padding(
            padding: const EdgeInsets.only(top: ZSpace.sm),
            child: ZCard(
              key: Key('fb-dispute-${d.id}'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(reasonLabel(s, d.reason), style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                Text(d.description, style: t.bodyMedium),
                const SizedBox(height: ZSpace.xs),
                Text(
                  switch (d.status) {
                    DisputeStatus.open => s['fbDisputeOpen'],
                    DisputeStatus.resolved => s['fbDisputeResolved'],
                    DisputeStatus.rejected => s['fbDisputeRejected'],
                  },
                  key: Key('fb-dispute-state-${d.id}'),
                  style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (d.resolution != null && d.resolution!.isNotEmpty) Text('${s['fbDecision']}: ${d.resolution}', style: t.bodyMedium),
              ]),
            ),
          ),
        const SizedBox(height: ZSpace.sm),
        if (hasOpen)
          Text(s['fbDisputeExists'], key: const Key('fb-dispute-exists'), style: t.bodyMedium?.copyWith(color: c.muted))
        else
          OutlinedButton(key: const Key('fb-report'), onPressed: () => _open(DisputeScreen(bookingId: widget.bookingId)), child: Text(s['fbReport'])),
      ],
    ]);
  }
}

String reasonLabel(Strings s, DisputeReason r) => switch (r) {
      DisputeReason.price => s['fbReasonPrice'],
      DisputeReason.quality => s['fbReasonQuality'],
      DisputeReason.noShow => s['fbReasonNoShow'],
      DisputeReason.damage => s['fbReasonDamage'],
      DisputeReason.other => s['fbReasonOther'],
    };

/// One tap sends one rating (single-flight); a duplicate answer from the server refreshes instead of failing silently.
class RatingScreen extends StatefulWidget {
  const RatingScreen({super.key, required this.bookingId});
  final String bookingId;

  @override
  State<RatingScreen> createState() => _RatingScreenState();
}

class _RatingScreenState extends State<RatingScreen> {
  int _rating = 0;
  final _comment = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    final api = BookingScope.of(context).api;
    if (_rating < 1) {
      setState(() => _error = s['fbPickRating']);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await api.submitReview(widget.bookingId, rating: _rating, comment: _comment.text);
      if (mounted) nav.pop();
    } on BookingApiException catch (e) {
      if (!mounted) return;
      if (e.status == 409 && e.code == 'already_reviewed') {
        nav.pop(); // the list reloads and shows the existing review
        return;
      }
      setState(() {
        _sending = false;
        _error = s['fbFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['fbFailed'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final c = ZangarColors.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: ListView(padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.lg), children: [
        Text(s['fbRateTitle'], style: t.headlineMedium),
        const SizedBox(height: ZSpace.md),
        Row(children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
              key: Key('star-$i'),
              tooltip: '${s['fbStars']} $i / 5',
              iconSize: 40,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: _sending ? null : () => setState(() => _rating = i),
              icon: Icon(i <= _rating ? Icons.star : Icons.star_border, color: i <= _rating ? c.pending.fg : c.muted),
            ),
        ]),
        const SizedBox(height: ZSpace.md),
        TextField(key: const Key('fb-comment'), controller: _comment, maxLength: 1000, maxLines: 4, decoration: InputDecoration(labelText: s['fbComment'])),
        if (_error != null) ...[
          const SizedBox(height: ZSpace.sm),
          Text(_error!, key: const Key('fb-error'), style: t.bodyMedium?.copyWith(color: c.danger, fontWeight: FontWeight.w600)),
        ],
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(padding: const EdgeInsets.all(ZSpace.md), child: FilledButton(key: const Key('fb-submit'), onPressed: _sending ? null : _send, child: Text(s['fbSubmit']))),
      ),
    );
  }
}

/// Report a problem with a completed order: one reason and a short description. The server allows one open report per order.
class DisputeScreen extends StatefulWidget {
  const DisputeScreen({super.key, required this.bookingId});
  final String bookingId;

  @override
  State<DisputeScreen> createState() => _DisputeScreenState();
}

class _DisputeScreenState extends State<DisputeScreen> {
  DisputeReason _reason = DisputeReason.quality;
  final _description = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    final s = Strings.of(context);
    final nav = Navigator.of(context);
    final api = BookingScope.of(context).api;
    if (_description.text.trim().isEmpty) {
      setState(() => _error = s['fbDescriptionRequired']);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await api.openDispute(widget.bookingId, reason: _reason, description: _description.text);
      if (mounted) nav.pop();
    } on BookingApiException catch (e) {
      if (!mounted) return;
      if (e.status == 409 && e.code == 'dispute_open') {
        nav.pop();
        return;
      }
      setState(() {
        _sending = false;
        _error = s['fbFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s['fbFailed'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final c = ZangarColors.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: ListView(padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.lg), children: [
        Text(s['fbDisputeTitle'], style: t.headlineMedium),
        const SizedBox(height: ZSpace.md),
        Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
          for (final r in DisputeReason.values)
            ChoiceChip(key: Key('reason-${r.name}'), label: Text(reasonLabel(s, r)), selected: _reason == r, onSelected: _sending ? null : (_) => setState(() => _reason = r)),
        ]),
        const SizedBox(height: ZSpace.md),
        TextField(key: const Key('fb-description'), controller: _description, maxLength: 1000, maxLines: 5, decoration: InputDecoration(labelText: s['fbDescription'])),
        if (_error != null) ...[
          const SizedBox(height: ZSpace.sm),
          Text(_error!, key: const Key('fb-error'), style: t.bodyMedium?.copyWith(color: c.danger, fontWeight: FontWeight.w600)),
        ],
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(padding: const EdgeInsets.all(ZSpace.md), child: FilledButton(key: const Key('fb-dispute-submit'), onPressed: _sending ? null : _send, child: Text(s['fbDisputeSubmit']))),
      ),
    );
  }
}
