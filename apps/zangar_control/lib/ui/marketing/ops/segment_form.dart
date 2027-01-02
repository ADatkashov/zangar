import 'package:material_ui/material_ui.dart';

import '../../../marketing/ops/audience_api.dart';
import '../../../marketing/ops/options_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import 'conditions_editor.dart';
import 'ops_form.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// `POST /segments`, with a counts-only preview of the unsaved rule.
class SegmentForm extends StatefulWidget {
  const SegmentForm({super.key, required this.api, required this.options, required this.audience});
  final AudienceApi api;
  final OptionsApi options;
  final String audience;

  @override
  State<SegmentForm> createState() => _SegmentFormState();
}

class _SegmentFormState extends State<SegmentForm> {
  late String _audience = widget.audience;
  final _name = TextEditingController();
  final _conditions = ConditionsController();
  String? _preview;

  @override
  void dispose() {
    _name.dispose();
    _conditions.dispose();
    super.dispose();
  }

  Future<void> _count() async {
    final l = Loc.of(context);
    String text;
    if (!_conditions.valid) {
      text = l['mk.fillConditions'];
    } else {
      try {
        final s = await widget.api.preview(_audience, _conditions.value);
        String n(int? v) => v == null ? l['mau.hidden'].replaceAll('{n}', '${s.minCohort}') : '$v';
        text = '${l['mau.people']}: ${n(s.size)} · ${l['mau.consented']}: ${n(s.reachable)}';
      } catch (e) {
        text = opsFailure(l, e);
      }
    }
    if (mounted) setState(() => _preview = text);
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return OpsForm(
      title: l['mk.seg.create'],
      submitLabel: l['mo.save'],
      submit: () => widget.api.create(_name.text.trim(), _audience, _conditions.value),
      children: [
        opsSelect(
          'segment-audience',
          l['mk.recipients'],
          _audience,
          {
            for (final a in const ['CLIENT', 'PRO', 'BUSINESS']) a: l['mau.$a'],
          },
          (v) => setState(() {
            _audience = v!;
            _conditions.keepOnly(_audience);
            _preview = null;
          }),
        ),
        opsField(l, 'segment-name', _name, l['mo.name'], required: true, max: 120),
        ConditionsEditor(
          key: ValueKey(_audience),
          controller: _conditions,
          subject: _audience,
          options: widget.options,
          onChanged: () => setState(() => _preview = null),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('segment-preview'),
            style: inlineButton,
            onPressed: _count,
            icon: const Icon(Icons.visibility_outlined),
            label: Text(l['mk.seg.preview']),
          ),
        ),
        if (_preview != null) Text(_preview!, key: const Key('segment-preview-result')),
        OpsNote(l['mau.note']),
      ],
    );
  }
}
