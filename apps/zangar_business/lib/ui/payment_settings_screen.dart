import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../payments/payment_models.dart';
import '../payments/payments_api.dart';
import 'biz_chrome.dart';
import 'payment_widgets.dart';
import 'strings.dart';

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
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final settings = _settings;
    final access = PartnerAccessScope.of(context);
    final canEdit = settings != null && settings.canEdit && (!access.known || access.role == 'OWNER');
    return Scaffold(
      appBar: BizAppBar(title: Text(s['paySettingsTitle'])),
      body: settings == null
          ? _failed
                ? ZErrorState(key: const Key('pay-settings-failed'), title: s['payLoadFailed'], message: payLoadErrorBody(s, _loadError), retryLabel: s['retry'], onRetry: _load)
                : ListView(padding: const EdgeInsets.all(ZSpace.md), children: const [ZSkeleton(height: 160)])
          : _body(s, settings, canEdit),
      bottomNavigationBar: canEdit
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(ZSpace.md),
                child: FilledButton(key: const Key('pay-save'), onPressed: _busy ? null : _save, child: Text(_busy ? '…' : s['paySave'])),
              ),
            )
          : null,
    );
  }

  Widget _body(Strings s, PaymentSettings settings, bool canEdit) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.xs, ZSpace.md, ZSpace.xs, ZSpace.sm),
      child: Text(text, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
    );
    final bps = settings.mode == 'online' ? settings.commissionBps : 0;
    return SingleChildScrollView(
      key: const Key('pay-settings'),
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PayCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PayRow(s['payCommission'], bps == 0 ? '0%' : '${bps / 100}%', strong: true),
                PayNote(s['payDirectNote']),
                if (!canEdit) PayNote(s['payReadOnly'], icon: Icons.lock_outline),
              ],
            ),
          ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: ZSpace.sm),
              child: Semantics(
                liveRegion: true,
                child: Text(_message!, key: const Key('pay-settings-message'), style: t.bodyMedium?.copyWith(color: _error ? z.danger : z.success.fg, fontWeight: FontWeight.w600)),
              ),
            ),
          heading(s['paySettingsMethods']),
          for (final kind in paymentMethods)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PayCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SwitchListTile(
                      key: Key('pay-enable-$kind'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(payMethodLabel(s, kind), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      value: _enabled[kind]!,
                      onChanged: canEdit ? (v) => setState(() => _enabled[kind] = v) : null,
                    ),
                    if (_enabled[kind]!)
                      TextField(
                        key: Key('pay-instructions-$kind'),
                        controller: _text[kind],
                        readOnly: !canEdit,
                        maxLength: canEdit ? 500 : null,
                        minLines: 1,
                        maxLines: 4,
                        decoration: InputDecoration(labelText: s['payInstructions'], hintText: s['payInstructionsHint'], hintMaxLines: 3),
                      ),
                  ],
                ),
              ),
            ),
          heading(s['payCollectors']),
          PayCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s['payCollectorsBody'], style: t.bodyMedium?.copyWith(color: z.muted)),
                if (settings.collectors.isEmpty) Padding(padding: const EdgeInsets.only(top: ZSpace.sm), child: Text(s['payCollectorsEmpty'])),
                for (final c in settings.collectors)
                  SwitchListTile(
                    key: Key('pay-collector-${c.specialistId}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(c.name),
                    subtitle: c.linked ? null : Text(s['payCollectorUnlinked']),
                    value: c.canConfirm,
                    onChanged: canEdit && !_busy ? (v) => _collector(c, v) : null,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
