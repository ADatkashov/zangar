import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../../admin/access_scope.dart';
import '../../settings/platform_settings_api.dart';
import '../../shell/unsaved_guard.dart';
import '../localization/platform_settings_loc.dart';
import '../wire_errors.dart';
import 'settings_common.dart';
import 'v31_parts.dart';

/// Order rules (slot 110): how long a company has to answer a new request and how soon a customer may book.
/// Writes are offered only with `ADMINS_MANAGE`; the server enforces the same permission and the value ranges.
class OrderPolicyScreen extends StatefulWidget {
  const OrderPolicyScreen({super.key, required this.api});
  final PlatformSettingsApi api;

  @override
  State<OrderPolicyScreen> createState() => _OrderPolicyScreenState();
}

class _OrderPolicyScreenState extends State<OrderPolicyScreen> {
  final _window = TextEditingController();
  final _lead = TextEditingController();
  Map<String, dynamic>? _policy;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _window.dispose();
    _lead.dispose();
    super.dispose();
  }

  void _show(Map<String, dynamic> policy) {
    _policy = policy;
    _window.text = '${policy['decisionWindowMinutes']}';
    _lead.text = '${policy['minLeadMinutes']}';
  }

  bool get _dirty => _policy != null && (_window.text != '${_policy!['decisionWindowMinutes']}' || _lead.text != '${_policy!['minLeadMinutes']}');

  /// The server's ranges, so an impossible value is refused before the request.
  static int? _within(String text, int min, int max) {
    final value = int.tryParse(text);
    return value == null || value < min || value > max ? null : value;
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final policy = await widget.api.orderPolicy();
      if (mounted) setState(() => _show(policy));
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final window = _within(_window.text, 15, 240), lead = _within(_lead.text, 0, 2880);
    if (window == null || lead == null) return;
    setState(() => _busy = true);
    try {
      final saved = await widget.api.setOrderPolicy(decisionWindowMinutes: window, minLeadMinutes: lead, version: _policy!['version'] as int);
      if (!mounted) return;
      setState(() => _show(saved));
      _say(PsStrings.of(context)['saved']);
    } on Object catch (e) {
      // A stale version keeps the draft on screen; reloading is the operator's choice.
      if (mounted) _say(wireErrorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  Widget _view(BuildContext context) {
    final p = PsStrings.of(context);
    final muted = ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted);
    final policy = _policy;
    if (policy == null) {
      return SettingsPage(
        title: p['orderPolicy'],
        children: [SettingsPending(error: _error, onRetry: _load)],
      );
    }
    final manage = AccessScope.can(context, Perm.adminsManage);
    final valid = _within(_window.text, 15, 240) != null && _within(_lead.text, 0, 2880) != null;
    Widget field(String key, TextEditingController controller, String label, String hint, int min, int max, {bool above = false}) {
      final input = TextField(
        key: Key(key),
        controller: controller,
        enabled: manage && !_busy,
        style: above ? ZV31Text.bodyStrong.copyWith(color: ZV31.of(context).ink) : null,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: above ? null : label,
          helperText: above ? null : '$hint $min–$max',
          helperMaxLines: 3,
          errorText: _within(controller.text, min, max) == null ? '${p['allowed']} $min–$max' : null,
        ),
      );
      if (!above) return input;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: ZV31Text.captionStrong.copyWith(color: ZV31.of(context).inkMuted)),
          const SizedBox(height: 6),
          Semantics(label: label, child: input),
          // The phone frame sets the hint flush with the label; an error replaces it.
          if (_within(controller.text, min, max) != null) ...[const SizedBox(height: 6), Text('$hint $min–$max', style: muted)],
        ],
      );
    }

    final updated = Text('${p['updated']}: ${serverStamp(policy['updatedAt'])}', style: muted);
    final save = FilledButton(
      key: const Key('op-save'),
      style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
      onPressed: _busy || !valid || !_dirty ? null : _save,
      child: Text(p['save']),
    );
    // The phone frame 9647:596998: labelled fields without a card and «Сохранить» pinned at the bottom.
    if (settingsPhone(context)) {
      return UnsavedChangesGuard(
        isDirty: () => _dirty,
        child: SettingsPage(
          title: p['orderPolicy'],
          isDirty: () => _dirty,
          back: true,
          footer: manage ? save : null,
          children: [
            SettingsInset(
              child: Column(
                key: const Key('op-card'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  field('op-window', _window, p['decisionWindow'], p['decisionWindowHint'], 15, 240, above: true),
                  const SizedBox(height: ZSpace.sm),
                  field('op-lead', _lead, p['minLead'], p['minLeadHint'], 0, 2880, above: true),
                  const SizedBox(height: ZSpace.sm),
                  updated,
                ],
              ),
            ),
          ],
        ),
      );
    }
    return UnsavedChangesGuard(
      isDirty: () => _dirty,
      child: SettingsPage(
        title: p['orderPolicy'],
        isDirty: () => _dirty,
        children: [
          SettingsInset(
            child: V31Pane(
              key: const Key('op-card'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  field('op-window', _window, p['decisionWindow'], p['decisionWindowHint'], 15, 240),
                  const SizedBox(height: ZSpace.md),
                  field('op-lead', _lead, p['minLead'], p['minLeadHint'], 0, 2880),
                  const SizedBox(height: ZSpace.md),
                  updated,
                  if (manage) ...[const SizedBox(height: ZSpace.md), save],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
