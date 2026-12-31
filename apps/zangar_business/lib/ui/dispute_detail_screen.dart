import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_colors.dart';
import 'dispute_composer.dart';
import 'dispute_message.dart';
import 'dispute_photos.dart';
import 'dispute_summary.dart';
import 'service_photos.dart';
import 'strings.dart';
import 'v31_company_kit.dart';
import 'v31_work_theme.dart';
import '../realtime/live_reload.dart';

/// One dispute on one page (BZ-V3-119/120): status, facts, decision and the
/// thread with its photos. The business participates in the thread (W6 partner
/// API); deciding stays with Control, so a decided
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

class _DisputeDetailScreenState extends State<DisputeDetailScreen> with LiveReload<DisputeDetailScreen> {
  static const _maxPhotos = 5;
  static const _maxPhotoBytes = 10 * 1024 * 1024;

  OrderDispute? _live;
  DisputeStatus get _status => _live?.status ?? widget.status;
  String? get _resolution => _live?.resolution ?? widget.resolution;
  DateTime? get _resolvedAt => _live?.resolvedAt ?? widget.resolvedAt;
  List<ThreadMessage>? _messages;
  bool _failed = false;
  bool _sending = false;
  bool get _frozen => _status != DisputeStatus.open || _decided;
  bool _decided = false;
  String? _notice;
  final _composer = TextEditingController();
  final _composerFocus = FocusNode();
  final List<_Draft> _drafts = [];
  int _draftSeq = 0;
  String? _pendingId;
  String? _pendingSignature;
  late final ServicePhotoPicker _picker = widget.photoPicker ?? SystemServicePhotoPicker('dispute.${widget.disputeId}');
  late final ServicePhotoUploader _uploader = widget.photoUploader ?? HttpServicePhotoUploader();

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.chat};

  @override
  String get liveBookingId => widget.bookingId;

  /// New messages and Control's decision; the typed reply and attached photos stay.
  @override
  Future<void> liveReload() async {
    await _load(silent: true);
    final dispute = (await widget.api.feedback(widget.bookingId)).disputes.where((d) => d.id == widget.disputeId).firstOrNull;
    if (!mounted || dispute == null) return;
    setState(() => _live = dispute);
  }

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

  final Map<String, Future<String>> _thumbFutures = {};

  Future<String> _thumbUrl(String photoId) =>
      _thumbFutures.putIfAbsent(photoId, () => widget.api.partnerDisputePhotoUrl(widget.bookingId, widget.disputeId, photoId));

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
    final photoIds = [
      for (final d in _drafts)
        if (d.serverId != null) d.serverId!,
    ];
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
      final r = await widget.api.partnerPostDisputeMessage(widget.bookingId, widget.disputeId, id: _pendingId!, body: text, photoIds: photoIds);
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
                  errorBuilder: (context, error, stack) =>
                      Padding(padding: const EdgeInsets.all(ZSpace.md), child: Text(s['disputeSendFailed'])),
                ),
              ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close']))],
      ),
    );
  }

  Widget _photoThumb(ThreadPhoto photo, {double size = 110, Key? key}) =>
      DisputeThumbnail(key: key, url: _thumbUrl(photo.id), onOpen: () => _openPhoto(photo), size: size);

  Widget _draftThumb(_Draft draft) {
    return Stack(
      key: Key('dispute-draft-${draft.localId}'),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(draft.bytes, width: 56, height: 56, fit: BoxFit.cover),
        ),
        if (draft.state == _DraftState.uploading)
          const Positioned.fill(
            child: ColoredBox(
              color: Color(0x66000000),
              child: Center(
                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
              ),
            ),
          ),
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
          const Positioned(bottom: 2, right: 2, child: Icon(Icons.check_circle, color: BizColors.successBright, size: 16)),
      ],
    );
  }

  Widget _thread(Strings s) {
    final messages = _messages;
    if (_failed && messages == null) {
      return ZErrorState(
        key: const Key('dispute-detail-error'),
        title: s['loadFailedTitle'],
        message: s['loadFailedBody'],
        retryLabel: s['retry'],
        onRetry: () => _load(),
      );
    }
    if (messages == null) return const ZSkeleton(height: 96);
    if (messages.isEmpty) return V31Note(s['disputeNoMessages']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, message) in messages.indexed) ...[
          if (i > 0) const SizedBox(height: 12),
          DisputeMessage(message: message, thumbnail: _photoThumb),
        ],
      ],
    );
  }

  Widget? _composerArea(BuildContext context) {
    final z = ZV31.of(context);
    if (_frozen || !PartnerAccessScope.of(context).canReplyDisputes) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_notice != null) Text(_notice!, key: const Key('dispute-composer-notice'), style: ZV31Text.captionStrong.copyWith(color: z.dangerFg)),
        DisputeComposer(
          controller: _composer,
          focus: _composerFocus,
          draftCount: _drafts.length,
          draftBuilder: (_, i) => _draftThumb(_drafts[i]),
          sending: _sending,
          onAttach: _addPhoto,
          onSend: _send,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _screen));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final composer = _composerArea(context);
    return V31Page(
      title: widget.orderNumber.isNotEmpty ? '${s['disputeSingular']} №${widget.orderNumber}' : s['disputesTitle'],
      backLabel: s['back'],
      body: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _load(silent: true),
                child: ListView(
                  key: const Key('dispute-detail'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(v31Gutter, 8, v31Gutter, 16),
                  children: [
                    DisputeSummary(
                      status: _status,
                      serviceTitle: widget.serviceTitle,
                      priceLabel: widget.priceLabel,
                      reason: widget.reason,
                      description: widget.description,
                      createdAt: widget.createdAt,
                      resolution: _resolution,
                      resolvedAt: _resolvedAt,
                    ),
                    const SizedBox(height: 16),
                    _thread(s),
                    if (_frozen) ...[const SizedBox(height: 12), KeyedSubtree(key: const Key('dispute-closed-banner'), child: DisputeClosed(status: _status))],
                  ],
                ),
              ),
            ),
            // Pinned, but never taller than most of the screen: large text scrolls inside it.
            if (composer != null)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: constraints.maxHeight * .7),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(v31Gutter, 0, v31Gutter, 16), child: composer),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
