import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'feedback_section.dart' show disputeReasonLabel;
import 'service_photos.dart';
import 'strings.dart';

/// One dispute in full (ref 32): header card + status banner, then
/// Детали / Переписка / Файлы / Решение tabs. The business participates in
/// the thread (W6 partner API); deciding stays with Control, so a decided
/// dispute freezes the composer. No DSP number or customer name is shown —
/// the partner contract carries neither.
class DisputeDetailScreen extends StatefulWidget {
  const DisputeDetailScreen({
    super.key,
    required this.api,
    required this.bookingId,
    required this.disputeId,
    this.orderNumber = '',
    this.serviceTitle = '',
    this.priceLabel,
    required this.reason,
    required this.description,
    required this.status,
    this.resolution,
    required this.createdAt,
    this.resolvedAt,
    this.photoPicker,
    this.photoUploader,
  });

  final OrdersApi api;
  final String bookingId;
  final String disputeId;
  final String orderNumber;
  final String serviceTitle;
  final String? priceLabel;
  final String reason;
  final String description;
  final DisputeStatus status;
  final String? resolution;
  final DateTime createdAt;
  final DateTime? resolvedAt;
  final ServicePhotoPicker? photoPicker;
  final ServicePhotoUploader? photoUploader;

  @override
  State<DisputeDetailScreen> createState() => _DisputeDetailScreenState();
}

enum _Tab { details, thread, files, resolution }

enum _DraftState { uploading, uploaded, failed }

class _Draft {
  _Draft(this.localId, this.bytes, this.contentType);
  final int localId;
  final Uint8List bytes;
  final String contentType;
  String? serverId;
  String? uploadUrl;
  _DraftState state = _DraftState.uploading;
}

class _DisputeDetailScreenState extends State<DisputeDetailScreen> {
  static const _maxPhotos = 5;
  static const _maxPhotoBytes = 10 * 1024 * 1024;

  _Tab _tab = _Tab.details;
  List<ThreadMessage>? _messages;
  bool _failed = false;
  bool _sending = false;
  bool get _frozen => widget.status != DisputeStatus.open || _decided;
  bool _decided = false;
  String? _notice;
  final _composer = TextEditingController();
  final _composerFocus = FocusNode();
  final List<_Draft> _drafts = [];
  int _draftSeq = 0;
  String? _pendingId;
  String? _pendingSignature;
  late final ServicePhotoPicker _picker = widget.photoPicker ?? SystemServicePhotoPicker();
  late final ServicePhotoUploader _uploader = widget.photoUploader ?? HttpServicePhotoUploader();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _composer.dispose();
    _composerFocus.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _failed = false);
    try {
      final messages = await widget.api.partnerDisputeMessages(widget.bookingId, widget.disputeId);
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (_messages == null) _failed = true;
      });
    }
  }

  List<ThreadPhoto> get _allPhotos => [for (final m in _messages ?? const <ThreadMessage>[]) ...m.photos];

  final Map<String, Future<String>> _thumbFutures = {};

  Future<String> _thumbUrl(String photoId) => _thumbFutures.putIfAbsent(
        photoId,
        () => widget.api.partnerDisputePhotoUrl(widget.bookingId, widget.disputeId, photoId),
      );

  String _newId() {
    final bytes = [for (var i = 0; i < 16; i++) Random.secure().nextInt(256)];
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String h(int i) => bytes[i].toRadixString(16).padLeft(2, '0');
    return '${h(0)}${h(1)}${h(2)}${h(3)}-${h(4)}${h(5)}-${h(6)}${h(7)}-${h(8)}${h(9)}-${h(10)}${h(11)}${h(12)}${h(13)}${h(14)}${h(15)}';
  }

  Future<void> _addPhoto() async {
    if (_frozen || _drafts.length >= _maxPhotos) {
      if (_drafts.length >= _maxPhotos && mounted) setState(() => _notice = Strings.of(context)['disputeSendFailed']);
      return;
    }
    PickedServicePhoto? picked;
    try {
      picked = await _picker.pick();
    } catch (_) {
      if (mounted) setState(() => _notice = Strings.of(context)['disputeSendFailed']);
      return;
    }
    if (picked == null || !mounted) return;
    if (picked.bytes.length > _maxPhotoBytes || picked.contentType == 'application/octet-stream') {
      setState(() => _notice = Strings.of(context)['disputeSendFailed']);
      return;
    }
    final draft = _Draft(_draftSeq++, picked.bytes, picked.contentType);
    setState(() {
      _drafts.add(draft);
      _notice = null;
    });
    await _upload(draft);
  }

  Future<void> _upload(_Draft draft) async {
    try {
      if (draft.serverId == null) {
        final ticket = await widget.api.partnerReserveDisputePhoto(
          widget.bookingId,
          widget.disputeId,
          contentType: draft.contentType,
          sizeBytes: draft.bytes.length,
        );
        draft.serverId = ticket.photo.id;
        draft.uploadUrl = ticket.uploadUrl;
      }
      await _uploader.put(draft.uploadUrl!, draft.bytes, draft.contentType);
      if (!mounted || !_drafts.contains(draft)) return;
      await widget.api.partnerConfirmDisputePhoto(widget.bookingId, widget.disputeId, draft.serverId!);
      draft.state = _DraftState.uploaded;
    } on OrdersApiException catch (e) {
      if (e.code == 'photo_limit' && _drafts.remove(draft)) {
        if (mounted) _notice = Strings.of(context)['disputeSendFailed'];
      } else {
        draft.state = _DraftState.failed;
      }
    } catch (_) {
      draft.state = _DraftState.failed;
    }
    if (mounted) setState(() {});
  }

  Future<void> _removeDraft(_Draft draft) async => setState(() => _drafts.remove(draft));

  Future<void> _send() async {
    final s = Strings.of(context);
    if (_sending || _frozen) return;
    final text = _composer.text.trim();
    if (text.isEmpty) return;
    if (_drafts.any((d) => d.state == _DraftState.uploading)) {
      setState(() => _notice = s['disputeSendFailed']);
      return;
    }
    if (_drafts.any((d) => d.state == _DraftState.failed)) {
      setState(() => _notice = s['disputeSendFailed']);
      return;
    }
    final photoIds = [for (final d in _drafts) if (d.serverId != null) d.serverId!];
    final signature = '$text|${photoIds.join(',')}';
    if (signature != _pendingSignature) {
      _pendingId = _newId();
      _pendingSignature = signature;
    }
    setState(() {
      _sending = true;
      _notice = null;
    });
    try {
      final r = await widget.api.partnerPostDisputeMessage(
        widget.bookingId,
        widget.disputeId,
        id: _pendingId!,
        body: text,
        photoIds: photoIds,
      );
      if (!mounted) return;
      _pendingId = null;
      _pendingSignature = null;
      _drafts.clear();
      _composer.clear();
      setState(() {
        _messages = [...(_messages ?? const []).where((m) => m.id != r.message.id), r.message];
      });
    } on OrdersApiException catch (e) {
      if (!mounted) return;
      if (e.status == 409 && e.code == 'invalid_state') {
        setState(() => _decided = true);
        await _load(silent: true);
      } else {
        setState(() => _notice = s['disputeSendFailed']);
      }
    } catch (_) {
      if (mounted) setState(() => _notice = s['disputeSendFailed']);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openPhoto(ThreadPhoto photo) async {
    final s = Strings.of(context);
    String? url;
    try {
      url = await widget.api.partnerDisputePhotoUrl(widget.bookingId, widget.disputeId, photo.id);
    } catch (_) {
      url = null;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('dispute-photo-dialog'),
        contentPadding: EdgeInsets.zero,
        content: url == null
            ? Padding(padding: const EdgeInsets.all(ZSpace.md), child: Text(s['disputeSendFailed']))
            : InteractiveViewer(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stack) => Padding(
                    padding: const EdgeInsets.all(ZSpace.md),
                    child: Text(s['disputeSendFailed']),
                  ),
                ),
              ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close'])),
        ],
      ),
    );
  }

  String _statusLabel(Strings s) => switch (widget.status) {
        DisputeStatus.open => s['disputeOpenShort'],
        DisputeStatus.resolved => s['disputeResolvedShort'],
        DisputeStatus.rejected => s['disputeRejectedShort'],
        DisputeStatus.cancelled => s['disputeCancelledShort'],
      };

  String _actorLabel(Strings s, String role) => switch (role) {
        'consumer' => s['disputeClientActor'],
        'business' => s['disputeCompanyActor'],
        'pro' => s['disputeProActor'],
        'control' => s['disputeControlActor'],
        _ => role,
      };

  Widget _photoThumb(ThreadPhoto photo, {double size = 84, Key? key}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget tile(Widget child) => Material(
          key: key,
          color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _openPhoto(photo),
            child: SizedBox(width: size, height: size, child: child),
          ),
        );
    return tile(FutureBuilder<String>(
      future: _thumbUrl(photo.id),
      builder: (context, snap) {
        final url = snap.data;
        if (url == null) {
          return const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)));
        }
        return Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stack) => const Icon(Icons.broken_image_outlined, color: Color(0xFF7025EF), size: 28),
        );
      },
    ));
  }

  Widget _banner(Strings s) {
    final theme = Theme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (IconData icon, Color bg, Color fg, String sub) = switch (widget.status) {
      DisputeStatus.open => (Icons.chat_bubble_outline, dark ? const Color(0xFF3A2430) : const Color(0xFFFDECEC), const Color(0xFFE5484D), s['disputeUnderReview']),
      DisputeStatus.resolved => (Icons.check_circle_outline, const Color(0xFFD9FBE7), const Color(0xFF067647), widget.resolution ?? ''),
      DisputeStatus.rejected => (Icons.highlight_off_outlined, dark ? const Color(0xFF3A2430) : const Color(0xFFFDECEC), const Color(0xFFE5484D), widget.resolution ?? ''),
      DisputeStatus.cancelled => (Icons.info_outline, Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E2350) : const Color(0xFFF1EEFB), const Color(0xFF7025EF), ''),
    };
    return Container(
      key: const Key('dispute-status-banner'),
      padding: const EdgeInsets.all(ZSpace.sm),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(icon, color: fg, size: 24),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_statusLabel(s), style: theme.textTheme.titleSmall?.copyWith(color: fg, fontWeight: FontWeight.w800)),
              if (sub.isNotEmpty) Text(sub, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _headerCard(Strings s) {
    final theme = Theme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(999)),
                child: const Icon(Icons.handyman_outlined, color: Color(0xFF7025EF), size: 26),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.serviceTitle.isNotEmpty)
                      Text(widget.serviceTitle, key: const Key('dispute-service-title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    if (widget.orderNumber.isNotEmpty)
                      Text('${s['orderWord']} №${widget.orderNumber}', style: theme.textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
                  ],
                ),
              ),
              if (widget.priceLabel != null)
                Text(widget.priceLabel!, key: const Key('dispute-price'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          _banner(s),
        ],
      ),
    );
  }

  Widget _tabBar(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget pill(_Tab tab, String label, Key key, {String? badge}) {
      final selected = _tab == tab;
      return Padding(
        padding: const EdgeInsets.only(right: ZSpace.sm),
        child: Material(
          color: selected ? const Color(0xFF7025EF) : colors.card,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(999),
            onTap: () => setState(() => _tab = tab),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 10),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: selected ? Colors.white : colors.ink, fontWeight: FontWeight.w700)),
                if (badge != null) ...[
                  const SizedBox(width: ZSpace.xs),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: selected ? Colors.white.withValues(alpha: 0.28) : colors.skeleton, borderRadius: BorderRadius.circular(999)),
                    child: Text(badge, style: theme.textTheme.bodySmall?.copyWith(color: selected ? Colors.white : colors.muted, fontWeight: FontWeight.w700)),
                  ),
                ],
              ]),
            ),
          ),
        ),
      );
    }

    final messageCount = _messages?.length;
    final photoCount = _messages == null ? null : _allPhotos.length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        pill(_Tab.details, s['disputeTabDetails'], const Key('dispute-tab-details')),
        pill(_Tab.thread, s['disputeTabThread'], const Key('dispute-tab-thread'), badge: messageCount == null ? null : '$messageCount'),
        pill(_Tab.files, s['disputeTabFiles'], const Key('dispute-tab-files'), badge: photoCount == null ? null : '$photoCount'),
        pill(_Tab.resolution, s['disputeTabResolution'], const Key('dispute-tab-resolution')),
      ]),
    );
  }

  Widget _factRow(Strings s, IconData icon, String label, String value) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(999)),
          child: Icon(icon, color: const Color(0xFF7025EF), size: 20),
        ),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: Text(label, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
        Flexible(child: Text(value, textAlign: TextAlign.end, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted))),
      ]),
    );
  }

  Widget _detailsTab(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final evidence = _allPhotos;
    final consumer = _messages?.where((m) => m.authorRole == 'consumer').firstOrNull;
    final business = _messages?.where((m) => m.authorRole == 'business').lastOrNull;
    Widget positionCard(String actor, ThreadMessage m, IconData icon) => ZCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(999)),
                  child: Icon(icon, color: const Color(0xFF7025EF), size: 19),
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: Text(actor, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
                Text(formatDayTime(s, m.createdAt), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
              ]),
              const SizedBox(height: ZSpace.xs),
              Text(m.body),
            ],
          ),
        );
    return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
      Text(s['disputeEssence'], style: theme.textTheme.titleMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: ZSpace.sm),
      ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: dark ? const Color(0xFF3A2430) : const Color(0xFFFDECEC), borderRadius: BorderRadius.circular(999)),
                child: const Icon(Icons.error_outline, color: Color(0xFFE5484D), size: 20),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(disputeReasonLabel(s, widget.reason), key: const Key('dispute-reason'), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    if (widget.description.isNotEmpty) Text(widget.description, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                  ],
                ),
              ),
            ]),
            const SizedBox(height: ZSpace.sm),
            Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
            _factRow(s, Icons.person_outline, s['disputeInitiator'], s['disputeInitiatorClient']),
            _factRow(s, Icons.calendar_month_outlined, s['disputeDate'], formatDayTime(s, widget.createdAt)),
          ],
        ),
      ),
      const SizedBox(height: ZSpace.md),
      Text(s['disputeEvidence'], style: theme.textTheme.titleMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: ZSpace.sm),
      ZCard(
        child: evidence.isEmpty
            ? Text(s['disputeNoFiles'], style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted))
            : Row(children: [
                for (final photo in evidence.take(3)) ...[
                  _photoThumb(photo, key: Key('dispute-evidence-${photo.id}')),
                  const SizedBox(width: ZSpace.sm),
                ],
                if (evidence.length > 3)
                  Material(
                    color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EEFB),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      key: const Key('dispute-evidence-more'),
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _tab = _Tab.files),
                      child: SizedBox(
                        width: 84,
                        height: 84,
                        child: Center(child: Text('+${evidence.length - 3}', style: theme.textTheme.titleMedium?.copyWith(color: const Color(0xFF7025EF), fontWeight: FontWeight.w800))),
                      ),
                    ),
                  ),
              ]),
      ),
      if (consumer != null || business != null) ...[
        const SizedBox(height: ZSpace.md),
        Text(s['disputePositions'], style: theme.textTheme.titleMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: ZSpace.sm),
        if (consumer != null) positionCard(s['disputeClientActor'], consumer, Icons.person_outline),
        if (consumer != null && business != null) const SizedBox(height: ZSpace.sm),
        if (business != null) positionCard(s['disputeCompanyActor'], business, Icons.apartment_outlined),
      ],
      if (!_frozen) ...[
        const SizedBox(height: ZSpace.md),
        OutlinedButton.icon(
          key: const Key('dispute-add-comment'),
          onPressed: () {
            setState(() => _tab = _Tab.thread);
            WidgetsBinding.instance.addPostFrameCallback((_) => _composerFocus.requestFocus());
          },
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
            foregroundColor: const Color(0xFF7025EF),
            side: const BorderSide(color: Color(0xFF7025EF)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: const Icon(Icons.chat_bubble_outline),
          label: Text(s['disputeAddComment']),
        ),
      ],
    ]);
  }

  Widget _messageCard(Strings s, ThreadMessage m) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return ZCard(
      key: Key('dispute-message-${m.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(_actorLabel(s, m.authorRole), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
            Text(formatDayTime(s, m.createdAt), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
          ]),
          const SizedBox(height: ZSpace.xs),
          Text(m.body),
          if (m.photos.isNotEmpty) ...[
            const SizedBox(height: ZSpace.sm),
            Wrap(
              spacing: ZSpace.sm,
              runSpacing: ZSpace.sm,
              children: [for (final p in m.photos) _photoThumb(p, key: Key('dispute-photo-${p.id}'))],
            ),
          ],
        ],
      ),
    );
  }

  Widget _draftThumb(_Draft draft) {
    return Stack(
      key: Key('dispute-draft-${draft.localId}'),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(draft.bytes, width: 56, height: 56, fit: BoxFit.cover),
        ),
        if (draft.state == _DraftState.uploading)
          const Positioned.fill(child: ColoredBox(color: Color(0x66000000), child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))))),
        if (draft.state == _DraftState.failed)
          Positioned.fill(
            child: ColoredBox(
              color: const Color(0x66000000),
              child: InkWell(
                key: Key('dispute-draft-retry-${draft.localId}'),
                onTap: () {
                  setState(() => draft.state = _DraftState.uploading);
                  _upload(draft);
                },
                child: const Center(child: Icon(Icons.refresh, color: Colors.white, size: 22)),
              ),
            ),
          ),
        Positioned(
          top: 0,
          right: 0,
          child: GestureDetector(
            key: Key('dispute-draft-remove-${draft.localId}'),
            onTap: () => _removeDraft(draft),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
              child: const Icon(Icons.close, color: Colors.white, size: 14),
            ),
          ),
        ),
        if (draft.state == _DraftState.uploaded)
          const Positioned(
            bottom: 2,
            right: 2,
            child: Icon(Icons.check_circle, color: Color(0xFF22C55E), size: 16),
          ),
      ],
    );
  }

  Widget _threadTab(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final messages = _messages;
    if (_failed && messages == null) {
      return ZErrorState(key: const Key('dispute-detail-error'), title: s['loadFailedTitle'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: () => _load());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: messages == null
              ? const Center(child: CircularProgressIndicator())
              : messages.isEmpty
                  ? Center(child: Text(s['disputeNoFiles'], style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)))
                  : ListView.separated(
                      padding: const EdgeInsets.all(ZSpace.md),
                      itemCount: messages.length,
                      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.sm),
                      itemBuilder: (context, i) => _messageCard(s, messages[i]),
                    ),
        ),
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.xs),
            child: Text(_notice!, key: const Key('dispute-composer-notice'), style: theme.textTheme.bodySmall?.copyWith(color: colors.danger, fontWeight: FontWeight.w600)),
          ),
        if (_frozen)
          Container(
            key: const Key('dispute-closed-banner'),
            width: double.infinity,
            margin: const EdgeInsets.all(ZSpace.md),
            padding: const EdgeInsets.all(ZSpace.md),
            decoration: BoxDecoration(color: colors.skeleton.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(14)),
            child: Text(s['disputeThreadClosed'], textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
          )
        else
          Container(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.md),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: colors.outline.withValues(alpha: 0.5)))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_drafts.isNotEmpty) ...[
                  SizedBox(
                    height: 60,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _drafts.length,
                      separatorBuilder: (_, _) => const SizedBox(width: ZSpace.sm),
                      itemBuilder: (context, i) => _draftThumb(_drafts[i]),
                    ),
                  ),
                  const SizedBox(height: ZSpace.sm),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      key: const Key('dispute-attach-photo'),
                      tooltip: s['svcPhotosAdd'],
                      onPressed: _sending ? null : _addPhoto,
                      icon: const Icon(Icons.attach_file, color: Color(0xFF7025EF)),
                    ),
                    Expanded(
                      child: TextField(
                        key: const Key('dispute-composer-input'),
                        controller: _composer,
                        focusNode: _composerFocus,
                        maxLength: 1000,
                        minLines: 1,
                        maxLines: 4,
                        decoration: InputDecoration(hintText: s['disputeMessageHint']),
                      ),
                    ),
                    const SizedBox(width: ZSpace.sm),
                    Flexible(
                      fit: FlexFit.loose,
                      child: FilledButton(
                        key: const Key('dispute-send'),
                        onPressed: _sending ? null : _send,
                        style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                        child: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(s['disputeSend']),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _filesTab(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final photos = _allPhotos;
    if (_messages == null) return const Center(child: CircularProgressIndicator());
    if (photos.isEmpty) {
      return Center(child: Text(s['disputeNoFiles'], key: const Key('dispute-no-files'), style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(ZSpace.md),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: ZSpace.sm, mainAxisSpacing: ZSpace.sm),
      itemCount: photos.length,
      itemBuilder: (context, i) => _photoThumb(photos[i], size: 110, key: Key('dispute-file-${photos[i].id}')),
    );
  }

  Widget _resolutionTab(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final resolution = widget.resolution?.trim() ?? '';
    return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
      ZCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Text(_statusLabel(s), key: const Key('dispute-resolution-status'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const Spacer(),
              if (widget.resolvedAt != null) Text(formatDayTime(s, widget.resolvedAt!), style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
            ]),
            const SizedBox(height: ZSpace.sm),
            if (resolution.isNotEmpty)
              Text(resolution, key: const Key('dispute-resolution-text'), style: theme.textTheme.bodyLarge)
            else
              Text(s['disputeNoResolution'], key: const Key('dispute-no-resolution'), style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
          ],
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final title = widget.orderNumber.isNotEmpty ? '${s['disputeSingular']} №${widget.orderNumber}' : s['disputesTitle'];
    return Scaffold(
      appBar: BizAppBar(
        title: Text(title),
        subtitle: widget.orderNumber.isNotEmpty ? '${s['orderWord']} №${widget.orderNumber}' : null,
        actions: [
          IconButton(
            key: const Key('dispute-menu'),
            tooltip: s['refresh'],
            onPressed: () => _load(silent: true),
            icon: const Icon(Icons.more_horiz),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _headerCard(s),
                const SizedBox(height: ZSpace.md),
                _tabBar(s),
              ],
            ),
          ),
          Expanded(
            child: switch (_tab) {
              _Tab.details => _detailsTab(s),
              _Tab.thread => _threadTab(s),
              _Tab.files => _filesTab(s),
              _Tab.resolution => _resolutionTab(s),
            },
          ),
        ],
      ),
    );
  }
}
