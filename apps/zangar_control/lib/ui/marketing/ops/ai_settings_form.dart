import 'package:material_ui/material_ui.dart';

import '../../../marketing/ops/ai_settings_api.dart';
import '../../localization/loc.dart';
import 'ops_form.dart';
import 'ops_widgets.dart';

/// Micro-dollars as dollars with up to two decimals.
String usd(int microUsd) {
  final text = (microUsd / 1000000).toStringAsFixed(2);
  return text.endsWith('.00') ? text.substring(0, text.length - 3) : text;
}

/// `PUT /ai/settings`. The server checks which capabilities each autonomy level allows.
class AiSettingsForm extends StatefulWidget {
  const AiSettingsForm({super.key, required this.api, required this.settings});
  final AiSettingsApi api;
  final AiSettings settings;

  @override
  State<AiSettingsForm> createState() => _AiSettingsFormState();
}

class _AiSettingsFormState extends State<AiSettingsForm> {
  late final AiSettings _was = widget.settings;
  late String _level = '${_was.autonomyLevel}';
  late bool _stop = _was.emergencyStop;
  late bool _external = _was.externalOpsEnabled;
  late bool _autopilot = _was.autopilotEnabled;
  late final _monthly = TextEditingController(text: usd(_was.monthlyLimitMicroUsd));
  late final _daily = TextEditingController(text: '${_was.maxDailySpendTenge}');
  late final _total = TextEditingController(text: '${_was.maxTotalSpendTenge}');

  @override
  void dispose() {
    _monthly.dispose();
    _daily.dispose();
    _total.dispose();
    super.dispose();
  }

  Future<void> _save() => widget.api.update(
    autonomyLevel: int.parse(_level),
    emergencyStop: _stop,
    externalOpsEnabled: _external,
    autopilotEnabled: _autopilot,
    monthlyLimitMicroUsd: (double.parse(_monthly.text.trim().replaceAll(',', '.')) * 1000000).round(),
    maxDailySpendTenge: int.parse(_daily.text.trim()),
    maxTotalSpendTenge: int.parse(_total.text.trim()),
  );

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    String? whole(String v) => (int.tryParse(v) ?? -1) < 0 ? l['mo.amountInvalid'] : null;
    Widget toggle(String key, bool value, ValueChanged<bool> set) => SwitchListTile(
      key: Key('ai-switch-$key'),
      contentPadding: EdgeInsets.zero,
      title: Text(l['mk.ai.$key']),
      value: value,
      onChanged: (v) => setState(() => set(v)),
    );
    return OpsForm(
      title: l['mk.ai.limits'],
      submitLabel: l['mo.save'],
      submit: _save,
      children: [
        opsSelect('ai-level', l['mk.ai.autonomy'], _level, {for (var i = 0; i <= 4; i++) '$i': '$i'}, (v) => _level = v!),
        OpsNote(l['mk.ai.levelNote']),
        toggle('stop', _stop, (v) => _stop = v),
        toggle('external', _external, (v) => _external = v),
        toggle('autopilot', _autopilot, (v) => _autopilot = v),
        opsField(
          l,
          'ai-monthly',
          _monthly,
          '${l['mk.ai.monthly']}, USD',
          required: true,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          check: (v) {
            final n = double.tryParse(v.replaceAll(',', '.'));
            return n == null || n < 0 ? l['mo.amountInvalid'] : null;
          },
        ),
        opsField(l, 'ai-daily', _daily, l['mk.ai.daily'], required: true, keyboard: TextInputType.number, check: whole),
        opsField(l, 'ai-total', _total, l['mk.ai.total'], required: true, keyboard: TextInputType.number, check: whole),
      ],
    );
  }
}
