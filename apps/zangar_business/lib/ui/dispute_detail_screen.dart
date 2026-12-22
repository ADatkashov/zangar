import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'dispute_composer.dart';
import 'dispute_facts.dart';
import 'dispute_message.dart';
import 'dispute_status.dart';
import 'dispute_tabs.dart';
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

  DisputeTab _tab = DisputeTab.details;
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
    return tile(
      FutureBuilder<String>(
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
          const Positioned(bottom: 2, right: 2, child: Icon(Icons.check_circle, color: Color(0xFF22C55E), size: 16)),
      ],
    );
  }

  Widget _threadTab(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: messages == null
              ? const Center(child: CircularProgressIndicator())
              : messages.isEmpty
              ? Center(
                  child: Text(s['disputeNoFiles'], style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(ZSpace.md),
                  itemCount: messages.length,
                  separatorBuilder: (_, _) => const SizedBox(height: ZSpace.sm),
                  itemBuilder: (context, i) => DisputeMessage(message: messages[i], thumbnail: _photoThumb),
                ),
        ),
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.xs),
            child: Text(
              _notice!,
              key: const Key('dispute-composer-notice'),
              style: theme.textTheme.bodySmall?.copyWith(color: colors.danger, fontWeight: FontWeight.w600),
            ),
          ),
        if (_frozen)
          Container(
            key: const Key('dispute-closed-banner'),
            width: double.infinity,
            margin: const EdgeInsets.all(ZSpace.md),
            padding: const EdgeInsets.all(ZSpace.md),
            decoration: BoxDecoration(color: colors.skeleton.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(14)),
            child: Text(
              s['disputeThreadClosed'],
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
            ),
          )
        else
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

  Widget _filesTab(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final photos = _allPhotos;
    if (_messages == null) return const Center(child: CircularProgressIndicator());
    if (photos.isEmpty) {
      return Center(
        child: Text(
          s['disputeNoFiles'],
          key: const Key('dispute-no-files'),
          style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(ZSpace.md),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: ZSpace.sm, mainAxisSpacing: ZSpace.sm),
      itemCount: photos.length,
      itemBuilder: (context, i) => _photoThumb(photos[i], size: 110, key: Key('dispute-file-${photos[i].id}')),
    );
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
                DisputeHeader(
                  orderNumber: widget.orderNumber,
                  serviceTitle: widget.serviceTitle,
                  priceLabel: widget.priceLabel,
                  status: widget.status,
                  resolution: widget.resolution,
                ),
                const SizedBox(height: ZSpace.md),
                DisputeTabs(
                  current: _tab,
                  messageCount: _messages?.length,
                  photoCount: _messages == null ? null : _allPhotos.length,
                  onSelect: (tab) => setState(() => _tab = tab),
                ),
              ],
            ),
          ),
          Expanded(
            child: switch (_tab) {
              DisputeTab.details => DisputeFacts(
                messages: _messages,
                reason: widget.reason,
                description: widget.description,
                createdAt: widget.createdAt,
                evidence: _allPhotos,
                thumbnail: _photoThumb,
                onFiles: () => setState(() => _tab = DisputeTab.files),
                onComment: _frozen
                    ? null
                    : () {
                        setState(() => _tab = DisputeTab.thread);
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted && _tab == DisputeTab.thread) _composerFocus.requestFocus();
                        });
                      },
              ),
              DisputeTab.thread => _threadTab(s),
              DisputeTab.files => _filesTab(s),
              DisputeTab.resolution => DisputeResolution(status: widget.status, resolution: widget.resolution, resolvedAt: widget.resolvedAt),
            },
          ),
        ],
      ),
    );
  }
}
