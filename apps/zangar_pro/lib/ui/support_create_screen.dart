import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'ids.dart';
import 'pro_unsaved_guard.dart';
import 'strings.dart';

class CreateRequestScreen extends StatefulWidget {
  const CreateRequestScreen({super.key, required this.api});
  final JobsApi api;

  @override
  State<CreateRequestScreen> createState() => CreateRequestScreenState();
}

class CreateRequestScreenState extends State<CreateRequestScreen> {
  String _category = 'order';
  final _message = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final s = Strings.of(context);
    final message = _message.text.trim();
    if (message.length < 5) {
      setState(() => _error = s['messageTooShort']);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.createSupport(
        newUuid(),
        category: _category,
        message: message,
      );
      if (mounted) Navigator.pop(context, true);
    } on JobsApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.supportLimit ? s['requestFailed'] : s['requestFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = s['requestFailed'];
      });
    }
  }

  String _catLabel(Strings s, String c) => switch (c) {
    'order' => s['cat_order'],
    'payment' => s['cat_payment'],
    'app' => s['cat_app'],
    _ => s['cat_other'],
  };

  @override
  Widget build(BuildContext context) => ProUnsavedGuard(
    listenable: _message,
    isDirty: () => _category != 'order' || _message.text.trim().isNotEmpty,
    child: Builder(builder: _buildForm),
  );

  Widget _buildForm(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    // Ref 77: category as a dropdown field, description with a 0/1000 counter
    // (the backend DTO caps the message at 1000). The mock's subject field and
    // file attachments have no Pro contract fields and are not faked.
    return Scaffold(
      appBar: AppBar(title: Text(s['createRequestTitle'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(
            s['category'],
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZSpace.xs),
          PopupMenuButton<String>(
            key: const Key('support-category-field'),
            initialValue: _category,
            position: PopupMenuPosition.under,
            onSelected: (v) => setState(() => _category = v),
            itemBuilder: (_) => [
              for (final code in const ['order', 'payment', 'app', 'other'])
                PopupMenuItem(
                  key: Key('support-cat-$code'),
                  value: code,
                  child: Text(_catLabel(s, code)),
                ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: z.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: z.outline.withValues(alpha: 0.7)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.support_agent_outlined,
                    color: z.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(_catLabel(s, _category))),
                  Icon(Icons.keyboard_arrow_down, color: z.muted, size: 26),
                ],
              ),
            ),
          ),
          const SizedBox(height: ZSpace.md),
          Text(
            s['supportDescription'],
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: ZSpace.xs),
          TextField(
            key: const Key('support-message'),
            controller: _message,
            maxLines: 5,
            maxLength: 1000,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: s['requestMessage'],
              errorText: _error,
              counterText: '',
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${_message.text.length} / 1000',
              style: t.bodySmall?.copyWith(color: z.muted),
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          FilledButton.icon(
            key: const Key('support-send'),
            onPressed: _busy ? null : _submit,
            icon: const Icon(Icons.send, size: 20),
            label: Text(_busy ? '…' : s['sendShort']),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
