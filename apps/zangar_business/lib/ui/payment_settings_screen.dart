import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../access/partner_access.dart';
import '../payments/payment_models.dart';
import '../payments/payments_api.dart';
import 'payment_widgets.dart';
import 'strings.dart';
import 'v31_company_kit.dart';
import 'v31_work_theme.dart';

/// Accepted payment methods with instructions, and which specialists may confirm payments.
/// Only the OWNER edits (the server's `canEdit`); a MANAGER reads.
class PaymentSettingsScreen extends StatefulWidget {
  const PaymentSettingsScreen({super.key, required this.api});
  final PaymentsApi api;

  @override
  State<PaymentSettingsScreen> createState() => _PaymentSettingsScreenState();
}

class _PaymentSettingsScreenState extends State<PaymentSettingsScreen> {
  PaymentSettings? _settings;
  final Map<String, bool> _enabled = {};
  final Map<String, TextEditingController> _text = {};
  bool _failed = false;
  Object? _loadError;
  bool _busy = false;
  String? _message;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _apply(PaymentSettings settings) {
    _settings = settings;
    for (final kind in paymentMethods) {
      final m = settings.methods.where((m) => m.kind == kind).firstOrNull;
      _enabled[kind] = m?.enabled ?? false;
      (_text[kind] ??= TextEditingController()).text = m?.instructions ?? '';
    }
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final settings = await widget.api.paymentSettings();
      if (mounted) setState(() => _apply(settings));
    } catch (e) {
      if (mounted) {
        setState(() {
          _failed = true;
          _loadError = e;
        });
      }
    }
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    if (!_enabled.values.any((v) => v)) {
      setState(() {
        _error = true;
        _message = s['payMethodsRequired'];
      });
      return;
    }
    await _run(() async {
      final next = await widget.api.saveMethods([
        for (final kind in paymentMethods) PaymentMethodSetting(kind: kind, enabled: _enabled[kind]!, instructions: _text[kind]!.text),
      ]);
      if (mounted) {
        setState(() {
          _apply(next);
          _message = s['paySaved'];
        });
      }
    });
  }

  Future<void> _collector(PaymentCollector c, bool value) => _run(() async {
    final next = await widget.api.setCollector(c.specialistId, value);
    // Keep unsaved method edits: only the collectors and permissions come from this answer.
    if (mounted) setState(() => _settings = next);
  });

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _message = null;
      _error = false;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = true;
          _message = payErrorText(s, e);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _page));

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    final settings = _settings;
    final access = PartnerAccessScope.of(context);
    final canEdit = settings != null && settings.canEdit && (!access.known || access.role == 'OWNER');
    return V31Page(
      title: s['paySettingsTitle'],
      backLabel: s['back'],
      footer: canEdit ? FilledButton(key: const Key('pay-save'), onPressed: _busy ? null : _save, child: Text(_busy ? '…' : s['paySave'])) : null,
      body: settings == null
          ? _failed
                ? payRoleRefused(_loadError)
                      ? BizNoAccessState(key: const Key('pay-settings-failed'), message: s['payErr_insufficient_role'])
                      : BizErrorState(key: const Key('pay-settings-failed'), title: s['payLoadFailed'], message: payLoadErrorBody(s, _loadError), retryLabel: s['retry'], onRetry: _load)
                : ListView(padding: const EdgeInsets.all(v31Gutter), children: const [ZSkeleton(height: 160)])
          : _body(context, s, settings, canEdit),
    );
  }

  Widget _body(BuildContext context, Strings s, PaymentSettings settings, bool canEdit) {
    final z = ZV31.of(context);
    final label = ZV31Text.subtitle.copyWith(color: z.ink);
    final bps = settings.mode == 'online' ? settings.commissionBps : 0;
    return SingleChildScrollView(
      key: const Key('pay-settings'),
      padding: const EdgeInsets.fromLTRB(v31Gutter, 0, v31Gutter, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!canEdit) ...[const SizedBox(height: 12), V31Note(s['payReadOnly'])],
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(_message!, key: const Key('pay-settings-message'), style: ZV31Text.bodyStrong.copyWith(color: _error ? z.dangerFg : z.successFg)),
              ),
            ),
          V31Heading(s['paySettingsMethods']),
          for (final kind in paymentMethods) ...[
            SwitchListTile(
              key: Key('pay-enable-$kind'),
              contentPadding: EdgeInsets.zero,
              title: Text(payMethodLabel(s, kind), style: label),
              value: _enabled[kind]!,
              onChanged: canEdit ? (v) => setState(() => _enabled[kind] = v) : null,
            ),
            if (_enabled[kind]!) ...[
              V31FieldLabel(s['payInstructions']),
              TextField(
                key: Key('pay-instructions-$kind'),
                controller: _text[kind],
                readOnly: !canEdit,
                maxLength: canEdit ? 500 : null,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(hintText: s['payInstructionsHint'], hintMaxLines: 3, counterText: ''),
              ),
              const SizedBox(height: 8),
            ],
          ],
          V31Heading(s['payCollectors']),
          V31Note(s['payCollectorsBody']),
          const SizedBox(height: 8),
          if (settings.collectors.isEmpty) V31Note(s['payCollectorsEmpty']),
          for (final c in settings.collectors)
            SwitchListTile(
              key: Key('pay-collector-${c.specialistId}'),
              contentPadding: EdgeInsets.zero,
              title: Text(c.name, style: label),
              subtitle: c.linked ? null : Text(s['payCollectorUnlinked']),
              value: c.canConfirm,
              onChanged: canEdit && !_busy ? (v) => _collector(c, v) : null,
            ),
          V31Fact(s['payCommission'], bps == 0 ? '0%' : '${bps / 100}%'),
          V31Note(s['payDirectNote']),
        ],
      ),
    );
  }
}
