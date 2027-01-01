import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../checkout/scope.dart' show CheckoutScope;
import '../disputes/scope.dart' show ThreadsScope;
import '../disputes/thread_controller.dart';
import '../disputes/threads_api.dart' show SupportThreadRef;
import '../ui/draft_photo.dart';
import '../ui/strings.dart';
import '../ui/unsaved_guard.dart';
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

  Future<void> _addPhoto() async {
    final source = await chooseSupportPhotoSource(context);
    if (source != null && mounted) await _draftController().addPhoto(source);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final drafts = _drafts;
    return UnsavedChangesGuard(
      listenable: _text,
      dirty: () => !_sending && (_text.text.trim().isNotEmpty || (_drafts?.photos.isNotEmpty ?? false)),
      child: AccountPage(
        title: s['supportCreateTitle'],
        backLabel: s['detailsBack'],
        listKey: const Key('support-create'),
        footer: ZV31Button(key: const Key('support-send'), label: s['supportSendAppeal'], loading: _sending, onPressed: _sending ? null : _send),
        children: [
          AccountTheme(
            builder: (context) {
              final z = ZV31.of(context);
              final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s['supportCategory'], style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final c in SupportCategory.values)
                    ZV31Chip(key: Key('support-cat-${c.name}'), label: supportCategoryLabel(s, c), selected: c == _category, onTap: () => setState(() => _category = c)),
                ]),
                const SizedBox(height: 16),
                ZV31Input(
                  label: s['supportDescriptionLabel'],
                  fieldKey: const Key('support-message'),
                  controller: _text,
                  hint: s['supportMessageHint'],
                  maxLines: 8,
                  maxLength: SupportCenter.maxLength,
                  onChanged: (_) => _error != null ? setState(() => _error = null) : null,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _text,
                    builder: (_, v, _) => Text('${v.text.characters.length} / ${SupportCenter.maxLength}', key: const Key('support-counter'), style: muted),
                  ),
                ),
                if (_error != null) Text(_error!, key: const Key('support-error'), style: ZV31Text.body.copyWith(color: z.dangerFg)),
                const SizedBox(height: 16),
                if ((drafts?.photos.isNotEmpty ?? false))
                  Wrap(spacing: 12, runSpacing: 12, children: [
                    for (final (i, p) in drafts!.photos.indexed)
                      DraftPhotoThumb(
                        photo: p,
                        imageKey: Key('support-draft-photo-$i'),
                        retryKey: Key('support-draft-retry-$i'),
                        removeKey: Key('support-draft-remove-$i'),
                        onRetry: () => drafts.retryPhoto(p),
                        onRemove: _sending ? null : () => drafts.removePhoto(p),
                      ),
                  ]),
                if ((drafts?.photos.length ?? 0) < maxThreadPhotos)
                  ZV31ListRow(
                    key: const Key('support-add-photo'),
                    title: s['supportAttachFiles'],
                    subtitle: s['supportFilesHint'],
                    leading: AccountGlyph(icon: Icons.upload_rounded, color: z.ink),
                    onTap: _sending ? null : _addPhoto,
                  ),
                if (drafts?.notice != null) Text(s[drafts!.notice!], style: muted),
                const SizedBox(height: 16),
                Text(s['supportNoChat'], key: const Key('support-no-chat'), style: muted),
              ]);
            },
          ),
        ],
      ),
    );
  }
}
