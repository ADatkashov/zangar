import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/scope.dart' show CheckoutScope;
import '../disputes/scope.dart' show ThreadsScope;
import '../disputes/thread_controller.dart';
import '../disputes/threads_api.dart' show SupportThreadRef;
import '../ui/ref_widgets.dart' show RefGradientButton;
import '../ui/strings.dart';
import 'address_book.dart';
import 'scope.dart';
import 'support_center.dart';
import 'support_layout.dart';
import 'support_pickers.dart';

/// Create an appeal (ref 42): topic dropdown, description with counter, photo attach
/// (images only — the storage contract has no PDF), honest no-push info plate, send.
class SupportCreateScreen extends StatefulWidget {
  const SupportCreateScreen({super.key});

  @override
  State<SupportCreateScreen> createState() => _SupportCreateScreenState();
}

class _SupportCreateScreenState extends State<SupportCreateScreen> {
  final _text = TextEditingController();
  SupportCategory _category = SupportCategory.order;
  bool _sending = false;
  String? _error;

  // Attachments at creation: photos are reserved/uploaded against the client-generated request
  // id (the same id the creation PUT uses) through a throwaway thread controller for that future thread.
  ThreadController? _drafts;
  String? _pendingId;

  void _onDrafts() {
    if (mounted) setState(() {});
  }

  ThreadController _draftController() {
    final existing = _drafts;
    if (existing != null) return existing;
    final id = _pendingId ??= AddressBook.newId();
    final checkout = CheckoutScope.of(context);
    return _drafts = ThreadController(ThreadsScope.of(context).api, SupportThreadRef(id), picker: checkout.picker, uploader: checkout.uploader)
      ..addListener(_onDrafts);
  }

  void _resetDrafts() {
    _drafts?.removeListener(_onDrafts);
    _drafts?.dispose();
    _drafts = null;
    _pendingId = null;
  }

  @override
  void dispose() {
    _resetDrafts();
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final drafts = _drafts;
    if (drafts != null && drafts.photosBusy) {
      setState(() => _error = s['thPhotosBusy']);
      return;
    }
    if (drafts != null && drafts.photosFailed) {
      setState(() => _error = s['thPhotosFailed']);
      return;
    }
    final photoIds = [
      for (final p in drafts?.photos ?? const <ThreadDraftPhoto>[])
        if (p.serverId != null) p.serverId!,
    ];
    setState(() {
      _sending = true;
      _error = null;
    });
    final result = await ShellScope.of(context).support.send(_category, _text.text, requestId: _pendingId, photoIds: photoIds);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _error = switch (result) {
        SupportSend.sent => null,
        SupportSend.tooShort => s['supportTooShort'],
        SupportSend.limit => s['supportLimit'],
        SupportSend.failed => s['supportFailed'],
      };
    });
    if (result == SupportSend.sent) {
      _text.clear();
      _resetDrafts();
      messenger.showSnackBar(SnackBar(content: Text(s['supportSent'])));
    }
  }

  Future<void> _pickCategory() async {
    final picked = await chooseSupportCategory(context, _category);
    if (picked != null && mounted) setState(() => _category = picked);
  }

  Future<void> _addPhoto() async {
    final source = await chooseSupportPhotoSource(context);
    if (source != null && mounted) await _draftController().addPhoto(source);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: supportScale(context, (context) {
          final u = context.hpx;
          final drafts = _drafts;
          return Column(
            children: [
              supportHeader(context, s['supportCreateTitle']),
              Expanded(
                child: ListView(
                  key: const Key('support-create'),
                  padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(32)),
                  children: [
                    Text(
                      s['supportCategory'],
                      style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink),
                    ),
                    SizedBox(height: u(18)),
                    Semantics(
                      button: true,
                      label: supportCategoryLabel(s, _category),
                      child: InkWell(
                        key: const Key('support-category-field'),
                        borderRadius: BorderRadius.circular(u(32)),
                        onTap: _pickCategory,
                        child: Container(
                          padding: EdgeInsets.all(u(28)),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(u(32)),
                            border: Border.all(color: c.cardBorder, width: 1.2),
                          ),
                          child: Row(
                            children: [
                              Icon(supportCategoryIcon(_category), size: u(44), color: c.accent),
                              SizedBox(width: u(20)),
                              Expanded(
                                child: Text(
                                  supportCategoryLabel(s, _category),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: zHomeText(size: u(30), weight: FontWeight.w600, color: c.ink),
                                ),
                              ),
                              Icon(Icons.keyboard_arrow_down_rounded, size: u(44), color: c.hint),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: u(36)),
                    Text(
                      s['supportDescriptionLabel'],
                      style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink),
                    ),
                    SizedBox(height: u(18)),
                    Container(
                      padding: EdgeInsets.fromLTRB(u(30), u(24), u(30), u(18)),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(u(32)),
                        border: Border.all(color: _error != null ? const Color(0xFFD92D20) : c.cardBorder, width: _error != null ? 1.8 : 1.2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            key: const Key('support-message'),
                            controller: _text,
                            minLines: 4,
                            maxLines: 6,
                            maxLength: SupportCenter.maxLength,
                            onChanged: (_) => _error != null ? setState(() => _error = null) : null,
                            style: zHomeText(size: u(30), color: c.ink, height: 1.35),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              counterText: '',
                              hintText: s['supportMessageHint'],
                              hintStyle: zHomeText(size: u(29), color: c.hint, height: 1.35),
                            ),
                          ),
                          SizedBox(height: u(10)),
                          Align(
                            alignment: Alignment.centerRight,
                            child: ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _text,
                              builder: (_, v, _) => Text(
                                '${v.text.characters.length} / ${SupportCenter.maxLength}',
                                key: const Key('support-counter'),
                                style: zHomeText(size: u(25), color: c.hint),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      SizedBox(height: u(14)),
                      Text(
                        _error!,
                        key: const Key('support-error'),
                        style: zHomeText(size: u(27), color: const Color(0xFFD92D20), height: 1.3),
                      ),
                    ],
                    SizedBox(height: u(36)),
                    Text(
                      s['supportAttachFiles'],
                      style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink),
                    ),
                    SizedBox(height: u(20)),
                    Wrap(
                      spacing: u(18),
                      runSpacing: u(18),
                      children: [
                        if (drafts != null)
                          for (var i = 0; i < drafts.photos.length; i++) _draftThumb(drafts, i),
                        if (drafts == null || drafts.photos.length < maxThreadPhotos)
                          Semantics(
                            button: true,
                            label: s['thAttach'],
                            child: InkWell(
                              key: const Key('support-add-photo'),
                              borderRadius: BorderRadius.circular(u(28)),
                              onTap: _sending ? null : _addPhoto,
                              child: Container(
                                width: u(150),
                                height: u(150),
                                decoration: BoxDecoration(
                                  color: c.card,
                                  borderRadius: BorderRadius.circular(u(28)),
                                  border: Border.all(color: c.accent.withValues(alpha: 0.45), width: 1.6),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.image_outlined, size: u(52), color: c.accent),
                                    SizedBox(height: u(8)),
                                    Text(
                                      s['supportAddFile'],
                                      maxLines: 2,
                                      textAlign: TextAlign.center,
                                      overflow: TextOverflow.ellipsis,
                                      style: zHomeText(size: u(24), weight: FontWeight.w600, color: c.accent, height: 1.2),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (drafts?.notice != null) ...[
                      SizedBox(height: u(14)),
                      Text(
                        s[drafts!.notice!],
                        style: zHomeText(size: u(26), color: c.hint),
                      ),
                    ],
                    SizedBox(height: u(18)),
                    Text(
                      s['supportFilesHint'],
                      style: zHomeText(size: u(26), color: c.hint, height: 1.35),
                    ),
                    SizedBox(height: u(28)),
                    Container(
                      padding: EdgeInsets.all(u(28)),
                      decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(32))),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline_rounded, size: u(44), color: c.accent),
                          SizedBox(width: u(20)),
                          Expanded(
                            child: Text(
                              s['supportNoChat'],
                              key: const Key('support-no-chat'),
                              style: zHomeText(size: u(27), color: c.ink, height: 1.35),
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
                  child: RefGradientButton(
                    buttonKey: const Key('support-send'),
                    label: s['supportSendAppeal'],
                    icon: Icons.send_rounded,
                    onPressed: _sending ? null : _send,
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _draftThumb(ThreadController drafts, int i) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final p = drafts.photos[i];
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(u(28)),
          child: Image.memory(p.bytes, width: u(150), height: u(150), fit: BoxFit.cover, key: Key('support-draft-photo-$i')),
        ),
        if (p.state == ThreadPhotoState.uploading)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black38,
              child: Center(
                child: SizedBox(
                  width: u(44),
                  height: u(44),
                  child: const CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                ),
              ),
            ),
          ),
        if (p.state == ThreadPhotoState.failed)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(u(28))),
              child: IconButton(
                key: Key('support-draft-retry-$i'),
                icon: Icon(Icons.refresh_rounded, size: u(48), color: Colors.white),
                onPressed: () => drafts.retryPhoto(p),
              ),
            ),
          ),
        Positioned(
          top: u(10),
          right: u(10),
          child: Semantics(
            button: true,
            label: sLabelRemove(),
            child: InkWell(
              key: Key('support-draft-remove-$i'),
              customBorder: const CircleBorder(),
              onTap: _sending ? null : () => drafts.removePhoto(p),
              child: Container(
                width: u(52),
                height: u(52),
                decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                child: Icon(Icons.close_rounded, size: u(32), color: Colors.white),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String sLabelRemove() => Strings.of(context)['delete'];
}
