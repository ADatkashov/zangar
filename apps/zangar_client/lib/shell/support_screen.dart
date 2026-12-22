import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/photo_io.dart' show PhotoSource;
import '../checkout/scope.dart' show CheckoutScope;
import '../disputes/scope.dart' show ThreadsScope;
import '../disputes/thread_controller.dart';
import '../disputes/thread_screens.dart';
import '../disputes/threads_api.dart' show SupportThreadRef;
import '../ui/ref_widgets.dart' show RefGradientButton;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort, formatTime;
import 'address_book.dart';
import 'scope.dart';
import 'support_center.dart';
import '../ui/unsaved_guard.dart';

String _categoryLabel(Strings s, SupportCategory c) => switch (c) {
      SupportCategory.order => s['supportCatOrder'],
      SupportCategory.payment => s['supportCatPayment'],
      SupportCategory.app => s['supportCatApp'],
      SupportCategory.other => s['supportCatOther'],
    };

IconData _categoryIcon(SupportCategory c) => switch (c) {
      SupportCategory.order => Icons.build_outlined,
      SupportCategory.payment => Icons.credit_card_outlined,
      SupportCategory.app => Icons.phone_android_outlined,
      SupportCategory.other => Icons.chat_bubble_outline_rounded,
    };

/// Centered title header (refs 41/42/43): back at left, balanced spacer at right.
Widget _centeredHeader(BuildContext context, String title) {
  final u = context.hpx;
  final c = ZHomeColors.of(context);
  return Padding(
    padding: EdgeInsets.fromLTRB(u(14), u(14), u(14), u(8)),
    child: Row(
      children: [
        Semantics(
          button: true,
          label: Strings.of(context)['detailsBack'],
          child: InkWell(
            key: const Key('checkout-back'),
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).maybePop(),
            child: SizedBox(width: u(96), height: u(96), child: Icon(Icons.arrow_back_rounded, size: u(54), color: c.accent)),
          ),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.ink, height: 1.15),
          ),
        ),
        SizedBox(width: u(96)),
      ],
    ),
  );
}
Widget _scaleWrap(BuildContext context, Widget Function(BuildContext context) body) {
  return LayoutBuilder(builder: (context, box) {
    return ZHomeScale(unit: ZHomeScale.unitFor(box.maxWidth), child: Builder(builder: body));
  });
}

/// Support hub (ref 41): medallion, intro, and navigation cards to the create form,
/// the appeals list and the FAQ. Quick-contact tiles (call/WhatsApp/email) are absent:
/// no owner-supplied contact config exists — recorded, not faked.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ShellScope.of(context).support.load();
    });
  }

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Widget _navCard(BuildContext context, {required Key key, required IconData icon, required String title, required String subtitle, required VoidCallback onTap}) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(32)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(u(32)),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(u(30)),
          child: Row(
            children: [
              Container(
                width: u(96),
                height: u(96),
                decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(28))),
                child: Icon(icon, size: u(50), color: c.accent),
              ),
              SizedBox(width: u(26)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                    SizedBox(height: u(6)),
                    Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), color: c.hint, height: 1.3)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: u(44), color: c.hint),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: _scaleWrap(
          context,
          (context) {
            final u = context.hpx;
            return Column(
              children: [
                _centeredHeader(context, s['support']),
                Expanded(
                  child: ListView(
                    key: const Key('support'),
                    padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(48)),
                    children: [
                      Center(
                        child: Container(
                          width: u(170),
                          height: u(170),
                          decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(48))),
                          child: Icon(Icons.headset_mic_outlined, size: u(92), color: c.accent),
                        ),
                      ),
                      SizedBox(height: u(28)),
                      Text(s['supportHubIntro'], textAlign: TextAlign.center, style: zHomeText(size: u(29), color: c.hint, height: 1.35)),
                      SizedBox(height: u(40)),
                      _navCard(
                        context,
                        key: const Key('support-create'),
                        icon: Icons.chat_bubble_outline_rounded,
                        title: s['supportCreateTitle'],
                        subtitle: s['supportCreateSub'],
                        onTap: () => _push(context, const SupportCreateScreen()),
                      ),
                      SizedBox(height: u(24)),
                      _navCard(
                        context,
                        key: const Key('support-appeals'),
                        icon: Icons.description_outlined,
                        title: s['supportMine'],
                        subtitle: s['supportAppealsSub'],
                        onTap: () => _push(context, const SupportAppealsScreen()),
                      ),
                      SizedBox(height: u(24)),
                      _navCard(
                        context,
                        key: const Key('support-faq'),
                        icon: Icons.help_outline_rounded,
                        title: s['supportFaqTitle'],
                        subtitle: s['supportFaqSub'],
                        onTap: () => _push(context, const SupportFaqScreen()),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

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
    return _drafts = ThreadController(
      ThreadsScope.of(context).api,
      SupportThreadRef(id),
      picker: checkout.picker,
      uploader: checkout.uploader,
    )..addListener(_onDrafts);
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
    final photoIds = [for (final p in drafts?.photos ?? const <ThreadDraftPhoto>[]) if (p.serverId != null) p.serverId!];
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
    final s = Strings.of(context);
    final picked = await showModalBottomSheet<SupportCategory>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) {
        final u = sheetContext.hpx;
        final c = ZHomeColors.of(sheetContext);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final cat in SupportCategory.values)
                InkWell(
                  key: Key('support-cat-${cat.name}'),
                  onTap: () => Navigator.of(sheetContext).pop(cat),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: u(30), vertical: u(26)),
                    child: Row(
                      children: [
                        Icon(_categoryIcon(cat), size: u(44), color: c.accent),
                        SizedBox(width: u(20)),
                        Expanded(child: Text(_categoryLabel(s, cat), style: zHomeText(size: u(30), weight: FontWeight.w600, color: c.ink))),
                        if (cat == _category) Icon(Icons.check_rounded, size: u(40), color: c.accent),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
    if (picked != null && mounted) setState(() => _category = picked);
  }

  Future<void> _addPhoto() async {
    final s = Strings.of(context);
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(key: const Key('support-photo-gallery'), leading: const Icon(Icons.photo_library_outlined), title: Text(s['thPhotoFromGallery']), onTap: () => Navigator.pop(sheetContext, PhotoSource.gallery)),
            ListTile(key: const Key('support-photo-camera'), leading: const Icon(Icons.photo_camera_outlined), title: Text(s['thPhotoFromCamera']), onTap: () => Navigator.pop(sheetContext, PhotoSource.camera)),
          ],
        ),
      ),
    );
    if (source != null && mounted) await _draftController().addPhoto(source);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return UnsavedChangesGuard(listenable: _text, dirty: () => !_sending && _text.text.trim().isNotEmpty, child: Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: _scaleWrap(
          context,
          (context) {
            final u = context.hpx;
            final drafts = _drafts;
            return Column(
              children: [
                _centeredHeader(context, s['supportCreateTitle']),
                Expanded(
                  child: ListView(
                    key: const Key('support-create'),
                    padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(32)),
                    children: [
                      Text(s['supportCategory'], style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink)),
                      SizedBox(height: u(18)),
                      Semantics(
                        button: true,
                        label: _categoryLabel(s, _category),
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
                                Icon(_categoryIcon(_category), size: u(44), color: c.accent),
                                SizedBox(width: u(20)),
                                Expanded(child: Text(_categoryLabel(s, _category), maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(30), weight: FontWeight.w600, color: c.ink))),
                                Icon(Icons.keyboard_arrow_down_rounded, size: u(44), color: c.hint),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: u(36)),
                      Text(s['supportDescriptionLabel'], style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink)),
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
                                builder: (_, v, _) => Text('${v.text.characters.length} / ${SupportCenter.maxLength}', key: const Key('support-counter'), style: zHomeText(size: u(25), color: c.hint)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_error != null) ...[
                        SizedBox(height: u(14)),
                        Text(_error!, key: const Key('support-error'), style: zHomeText(size: u(27), color: const Color(0xFFD92D20), height: 1.3)),
                      ],
                      SizedBox(height: u(36)),
                      Text(s['supportAttachFiles'], style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink)),
                      SizedBox(height: u(20)),
                      Wrap(
                        spacing: u(18),
                        runSpacing: u(18),
                        children: [
                          if (drafts != null) for (var i = 0; i < drafts.photos.length; i++) _draftThumb(drafts, i),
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
                                      Text(s['supportAddFile'], maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(24), weight: FontWeight.w600, color: c.accent, height: 1.2)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (drafts?.notice != null) ...[
                        SizedBox(height: u(14)),
                        Text(s[drafts!.notice!], style: zHomeText(size: u(26), color: c.hint)),
                      ],
                      SizedBox(height: u(18)),
                      Text(s['supportFilesHint'], style: zHomeText(size: u(26), color: c.hint, height: 1.35)),
                      SizedBox(height: u(28)),
                      Container(
                        padding: EdgeInsets.all(u(28)),
                        decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(32))),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.info_outline_rounded, size: u(44), color: c.accent),
                            SizedBox(width: u(20)),
                            Expanded(child: Text(s['supportNoChat'], key: const Key('support-no-chat'), style: zHomeText(size: u(27), color: c.ink, height: 1.35))),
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
          },
        ),
      ),
    ));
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
              child: Center(child: SizedBox(width: u(44), height: u(44), child: const CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))),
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

enum _AppealsFilter { all, open, closed }

/// My appeals (ref 43): status-filter chips (counts from the real list) and appeal cards
/// opening the correspondence thread. There is no «in progress» state in the contract
/// (only answered or not), so that chip is honestly absent.
class SupportAppealsScreen extends StatefulWidget {
  const SupportAppealsScreen({super.key});

  @override
  State<SupportAppealsScreen> createState() => _SupportAppealsScreenState();
}

class _SupportAppealsScreenState extends State<SupportAppealsScreen> {
  _AppealsFilter _filter = _AppealsFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ShellScope.of(context).support.load();
    });
  }

  Future<void> _openThread(SupportRequest r) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SupportThreadScreen(request: r)));
    // A reply in the thread reopens the request server-side; reload the mirrored status.
    if (mounted) ShellScope.of(context).support.load();
  }

  Future<void> _create() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SupportCreateScreen()));
    if (mounted) ShellScope.of(context).support.load();
  }

  Widget _chip(BuildContext context, {required Key key, required String label, int? count, required bool selected, required VoidCallback onTap}) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(u(60)),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: u(32), vertical: u(18)),
        decoration: BoxDecoration(
          color: selected ? c.accent : c.tile,
          borderRadius: BorderRadius.circular(u(60)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: zHomeText(size: u(28), weight: FontWeight.w700, color: selected ? Colors.white : c.ink)),
            if (count != null) ...[
              SizedBox(width: u(12)),
              Container(
                padding: EdgeInsets.symmetric(horizontal: u(14), vertical: u(4)),
                decoration: BoxDecoration(color: selected ? Colors.white.withValues(alpha: 0.25) : c.card, borderRadius: BorderRadius.circular(u(30))),
                child: Text('$count', style: zHomeText(size: u(24), weight: FontWeight.w800, color: selected ? Colors.white : c.accent)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final center = ShellScope.of(context).support;
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: _scaleWrap(
          context,
          (context) {
            final u = context.hpx;
            return Column(
              children: [
                _centeredHeader(context, s['supportMine']),
                Expanded(
                  child: ListenableBuilder(
                    listenable: center,
                    builder: (context, _) {
                      final items = center.items;
                      final openCount = items.where((r) => !r.answered).length;
                      final closedCount = items.length - openCount;
                      final filtered = [
                        for (final r in items)
                          if (_filter == _AppealsFilter.all || (_filter == _AppealsFilter.open) == !r.answered) r,
                      ];
                      return Column(
                        children: [
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(8)),
                            child: Row(
                              children: [
                                _chip(context, key: const Key('appeals-filter-all'), label: s['homeAll'], selected: _filter == _AppealsFilter.all, onTap: () => setState(() => _filter = _AppealsFilter.all)),
                                SizedBox(width: u(16)),
                                _chip(context, key: const Key('appeals-filter-open'), label: s['supportFilterOpen'], count: openCount, selected: _filter == _AppealsFilter.open, onTap: () => setState(() => _filter = _AppealsFilter.open)),
                                SizedBox(width: u(16)),
                                _chip(context, key: const Key('appeals-filter-closed'), label: s['supportFilterClosed'], count: closedCount, selected: _filter == _AppealsFilter.closed, onTap: () => setState(() => _filter = _AppealsFilter.closed)),
                              ],
                            ),
                          ),
                          Expanded(
                            child: ListView(
                              key: const Key('support-appeals'),
                              padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(32)),
                              children: [
                                if (center.loadFailed)
                                  Padding(
                                    padding: EdgeInsets.only(bottom: u(24)),
                                    child: Text(s['supportListFailed'], key: const Key('support-list-failed'), style: zHomeText(size: u(28), color: const Color(0xFFD92D20))),
                                  ),
                                if (filtered.isEmpty && !center.loading)
                                  Padding(
                                    padding: EdgeInsets.only(top: u(80)),
                                    child: Text(s['supportAppealsEmpty'], textAlign: TextAlign.center, style: zHomeText(size: u(29), color: c.hint)),
                                  ),
                                for (final r in filtered) ...[
                                  _appealCard(r),
                                  SizedBox(height: u(24)),
                                ],
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(28)),
                    child: RefGradientButton(
                      buttonKey: const Key('appeals-create'),
                      label: s['supportCreateTitle'],
                      icon: Icons.chat_bubble_outline_rounded,
                      onPressed: _create,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _appealCard(SupportRequest r) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final s = Strings.of(context);
    final shortId = '#${r.id.length > 8 ? r.id.substring(0, 8) : r.id}';
    return Container(
      key: Key('support-request-${r.id}'),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(32)),
        border: Border.all(color: c.cardBorder, width: 1.2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(u(32)),
        onTap: () => _openThread(r),
        child: Padding(
          padding: EdgeInsets.all(u(28)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: u(96),
                height: u(96),
                decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(28))),
                child: Icon(_categoryIcon(r.category), size: u(50), color: c.accent),
              ),
              SizedBox(width: u(24)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(shortId, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(26), weight: FontWeight.w600, color: c.hint))),
                        ZStatusBadge(kind: r.answered ? ZStatusKind.success : ZStatusKind.pending, label: r.answered ? s['supportAppealClosed'] : s['supportAppealOpen']),
                      ],
                    ),
                    SizedBox(height: u(6)),
                    Text(_categoryLabel(s, r.category), maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                    SizedBox(height: u(6)),
                    Text(r.message, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), color: c.hint, height: 1.3)),
                    SizedBox(height: u(8)),
                    Text('${formatDayShort(s.lang, r.createdAt)} ${r.createdAt.year}, ${formatTime(r.createdAt)}', style: zHomeText(size: u(25), color: c.hint)),
                    if (r.reply != null) ...[
                      SizedBox(height: u(16)),
                      Divider(height: 1, color: c.cardBorder),
                      SizedBox(height: u(16)),
                      Text(s['supportReply'], style: zHomeText(size: u(26), weight: FontWeight.w700, color: c.ink)),
                      SizedBox(height: u(6)),
                      Text(r.reply!, key: Key('support-reply-${r.id}'), style: zHomeText(size: u(28), color: c.ink, height: 1.35)),
                    ],
                  ],
                ),
              ),
              SizedBox(width: u(12)),
              Padding(padding: EdgeInsets.only(top: u(8)), child: Icon(Icons.chevron_right_rounded, size: u(40), color: c.hint)),
            ],
          ),
        ),
      ),
    );
  }
}

/// FAQ (extracted from the old combined support page; accordion keys preserved).
class SupportFaqScreen extends StatelessWidget {
  const SupportFaqScreen({super.key});

  static const _faq = [('faqCancelQ', 'faqCancelA'), ('faqPriceQ', 'faqPriceA'), ('faqProblemQ', 'faqProblemA'), ('faqSignInQ', 'faqSignInA')];

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: _scaleWrap(
          context,
          (context) {
            final u = context.hpx;
            return Column(
              children: [
                _centeredHeader(context, s['supportFaqTitle']),
                Expanded(
                  child: ListView(
                    key: const Key('support-faq-page'),
                    padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(48)),
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(u(32)),
                          border: Border.all(color: c.cardBorder, width: 1.2),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < _faq.length; i++) ...[
                              if (i > 0) Divider(height: 1, indent: u(30), endIndent: u(30), color: c.cardBorder),
                              ExpansionTile(
                                key: Key('faq-${_faq[i].$1}'),
                                shape: const Border(),
                                collapsedShape: const Border(),
                                title: Text(s[_faq[i].$1], style: zHomeText(size: u(29), weight: FontWeight.w700, color: c.ink, height: 1.3)),
                                childrenPadding: EdgeInsets.fromLTRB(u(30), 0, u(30), u(28)),
                                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                                children: [Text(s[_faq[i].$2], style: zHomeText(size: u(28), color: c.hint, height: 1.4))],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
