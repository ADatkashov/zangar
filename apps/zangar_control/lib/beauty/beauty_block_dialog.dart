import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_kit.dart';

/// What the BFF forwards in a path segment; Keycloak subjects are UUIDs.
final _subjectPattern = RegExp(r'^[A-Za-z0-9_-]+$');

/// Confirms a Beauty block, or the unblock of [unblock], and sends it. A refusal stays in the dialog with what was
/// typed. Composed after frames 127:246438 (block) and 127:249033 (unblock) of the Home Services client card; the
/// client ID field has no frame. Returns the text to report, or null when the operator gave up.
Future<String?> showBeautyBlockDialog(BuildContext context, BeautyControlApi api, {String? unblock}) =>
    showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PeopleTheme(builder: (_) => _BlockDialog(api: api, unblock: unblock)),
    );

class _BlockDialog extends StatefulWidget {
  const _BlockDialog({required this.api, required this.unblock});
  final BeautyControlApi api;
  final String? unblock;

  @override
  State<_BlockDialog> createState() => _BlockDialogState();
}

class _BlockDialogState extends State<_BlockDialog> {
  final _subject = TextEditingController();
  final _reason = TextEditingController();
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _subject.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = Strings.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final unblock = widget.unblock;
      if (unblock != null) {
        await widget.api.unblockClient(unblock);
        navigator.pop(s['beautyUnblockDone']);
      } else {
        final reason = _reason.text.trim();
        final block = await widget.api.blockClient(_subject.text.trim(), reason);
        navigator.pop(s[block.reason == reason ? 'beautyBlockDone' : 'beautyBlockAlready']);
      }
    } on BeautyException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e;
        });
      }
    }
  }

  Widget _label(ZV31 z, String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(text, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final block = widget.unblock == null;
    final subject = _subject.text.trim();
    final badSubject = subject.isNotEmpty && !_subjectPattern.hasMatch(subject);
    final ready = !_busy && (!block || (subject.isNotEmpty && !badSubject && _reason.text.trim().isNotEmpty));
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusCard)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s[block ? 'beautyBlockTitle' : 'beautyUnblockTitle'], style: ZV31Text.title.copyWith(color: z.ink)),
                const SizedBox(height: 16),
                Text(s[block ? 'beautyBlockBody' : 'beautyUnblockBody'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
                if (block) ...[
                  _label(z, s['beautyClientId']),
                  TextField(
                    key: const Key('beauty-block-subject'),
                    controller: _subject,
                    enabled: !_busy,
                    autofocus: true,
                    autocorrect: false,
                    maxLength: 128,
                    onChanged: (_) => setState(() => _error = null),
                    decoration: InputDecoration(
                      counterText: '',
                      helperText: s['beautyClientIdHelp'],
                      helperMaxLines: 3,
                      errorText: badSubject ? s['beautyClientIdInvalid'] : null,
                      errorMaxLines: 3,
                    ),
                  ),
                  _label(z, s['beautyBlockReason']),
                  TextField(
                    key: const Key('beauty-block-reason'),
                    controller: _reason,
                    enabled: !_busy,
                    maxLength: 500,
                    minLines: 1,
                    maxLines: 4,
                    onChanged: (_) => setState(() => _error = null),
                    decoration: const InputDecoration(counterText: ''),
                  ),
                ] else ...[
                  const SizedBox(height: 16),
                  Text(widget.unblock!, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      s[beautyErrorKey(_error!)],
                      key: const Key('beauty-block-error'),
                      style: ZV31Text.body.copyWith(color: z.dangerFg),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      key: const Key('beauty-block-cancel'),
                      style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(120, 48))),
                      onPressed: _busy ? null : () => Navigator.of(context).pop(),
                      child: Text(s['cancel']),
                    ),
                    FilledButton(
                      key: const Key('beauty-block-confirm'),
                      style: block
                          ? dangerSoftButton(context).copyWith(minimumSize: const WidgetStatePropertyAll(Size(180, 48)))
                          : const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(200, 48))),
                      onPressed: ready ? _submit : null,
                      child: Text(s[block ? 'beautyBlock' : 'beautyUnblock']),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
