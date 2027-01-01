import 'package:material_ui/material_ui.dart';

import '../../localization/loc.dart';
import '../marketing_format.dart';
import '../phone/phone_fields.dart';
import 'ops_form.dart';

/// An optional date chosen from a calendar, kept as `yyyy-mm-dd`.
class OpsDateField extends StatelessWidget {
  const OpsDateField({super.key, required this.fieldKey, required this.label, required this.value, required this.onChanged});
  final String fieldKey;
  final String label;
  final String value;
  final ValueChanged<String> onChanged;

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: value.isEmpty ? DateTime.now() : DateTime.parse(value),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && context.mounted) onChanged(isoDate(picked));
  }

  @override
  Widget build(BuildContext context) {
    final clear = value.isEmpty ? null : () => onChanged('');
    final clearLabel = Loc.of(context)['mct.clear'];
    if (PhoneForm.of(context)) {
      return PhonePickField(
        fieldKey: Key(fieldKey),
        label: label,
        value: value.isEmpty ? '—' : shortDate(DateTime.parse(value)),
        onTap: () => _pick(context),
        onClear: clear,
        clearLabel: clearLabel,
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: InputChip(
        key: Key(fieldKey),
        label: Text(value.isEmpty ? label : '$label: ${shortDate(DateTime.parse(value))}'),
        onDeleted: clear,
        deleteButtonTooltipMessage: clearLabel,
        onPressed: () => _pick(context),
      ),
    );
  }
}

/// Midnight of [date] in the business time zone (UTC+5).
String businessMidnight(String date) => '${date}T00:00:00+05:00';
