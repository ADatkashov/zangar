import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'ids.dart';
import 'pro_comms_page.dart';
import 'pro_v31.dart';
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

  /// The order the request is about, when the specialist picked one of their own.
  Job? _order;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  String? _pendingId, _pendingSignature;

  Future<void> _submit() async {
    if (_busy) return;
    final s = Strings.of(context);
    final message = _message.text.trim();
    final bookingId = _order?.id;
    if (message.length < 5) {
      setState(() => _error = s['messageTooShort']);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // The same request keeps its id until the server answers: a retry must not open a second ticket.
      final signature = '$_category\n$bookingId\n$message';
      if (signature != _pendingSignature) {
        _pendingSignature = signature;
        _pendingId = newUuid();
      }
      await widget.api.createSupport(
        _pendingId!,
        category: _category,
        message: message,
        bookingId: bookingId,
      );
      if (mounted) Navigator.pop(context, true);
    } on JobsApiException {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = s['requestFailed'];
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

  static String _orderLabel(Job j) =>
      j.orderNumber == null ? j.serviceTitle : '№${j.orderNumber} · ${j.serviceTitle}';

  /// The order is optional: «no order» or one of the specialist's own jobs.
  Future<void> _pickOrder() async {
    final s = Strings.of(context);
    final List<Job> jobs;
    try {
      jobs = await widget.api.list();
    } catch (_) {
      if (mounted) setState(() => _error = s['requestFailed']);
      return;
    }
    if (!mounted) return;
    final picked = await showModalBottomSheet<(Job?,)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => ProV31(
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ZV31SheetHeader(title: s['orderWord'], closeLabel: s['close']),
                const SizedBox(height: ZSpace.sm),
                ZV31ChoiceRow(
                  key: const Key('support-order-none'),
                  radio: true,
                  title: s['supportNoOrder'],
                  selected: _order == null,
                  onTap: () => Navigator.of(sheet).pop<(Job?,)>((null,)),
                ),
                for (final j in jobs)
                  ZV31ChoiceRow(
                    key: Key('support-order-${j.id}'),
                    radio: true,
                    title: _orderLabel(j),
                    selected: _order?.id == j.id,
                    onTap: () => Navigator.of(sheet).pop<(Job?,)>((j,)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _order = picked.$1);
  }

  @override
  Widget build(BuildContext context) => ProUnsavedGuard(
    listenable: _message,
    isDirty: () => _category != 'order' || _order != null || _message.text.trim().isNotEmpty,
    child: Builder(builder: _buildForm),
  );

  /// `Pro / Profile / create support request` (frame 127:204029): category, optional order, message and «Отправить».
  /// The 1000 character limit is the DTO's cap.
  Widget _buildForm(BuildContext context) {
    final s = Strings.of(context);
    return ProCommsPage(
      title: s['createRequestTitle'],
      bottom: FilledButton(
        key: const Key('support-send'),
        onPressed: _busy ? null : _submit,
        child: Text(_busy ? '…' : s['sendShort'], textAlign: TextAlign.center),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        children: [
          ProLabeled(label: s['category'], child: _categoryField(s)),
          const SizedBox(height: 12),
          ProLabeled(
            label: s['supportOrderOptional'],
            child: _Picker(
              key: const Key('support-order-field'),
              value: _order == null ? s['supportNoOrder'] : _orderLabel(_order!),
              onTap: _pickOrder,
            ),
          ),
          const SizedBox(height: 12),
          ProLabeled(
            label: s['supportMessage'],
            child: TextField(
              key: const Key('support-message'),
              controller: _message,
              minLines: 1,
              maxLines: 8,
              maxLength: 1000,
              style: ZV31Text.bodyStrong.copyWith(color: ZV31.of(context).ink),
              decoration: InputDecoration(hintText: s['requestMessage'], counterText: ''),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: ZSpace.sm),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  key: const Key('support-error'),
                  style: ZV31Text.caption.copyWith(color: ZV31.of(context).dangerFg),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _categoryField(Strings s) => PopupMenuButton<String>(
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
    child: _Picker(value: _catLabel(s, _category)),
  );
}

/// A field that opens a choice, drawn as the frame's inputs.
class _Picker extends StatelessWidget {
  const _Picker({super.key, required this.value, this.onTap});

  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final field = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: z.surface,
        borderRadius: BorderRadius.circular(z.radiusControl),
        border: Border.all(color: z.controlBorder),
      ),
      child: Row(
        spacing: 12,
        children: [
          Expanded(child: Text(value, style: ZV31Text.bodyStrong.copyWith(color: z.ink))),
          ZV31Icon(ZV31Glyph.chevronDown, size: 20, color: z.inkMuted),
        ],
      ),
    );
    if (onTap == null) return field;
    return Semantics(
      button: true,
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(z.radiusControl), child: field),
    );
  }
}
