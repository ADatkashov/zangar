import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../home/home_models.dart';
import '../localization/loc.dart';
import '../marketing/marketing_format.dart' show dateTime;

/// City wall clock of a stored instant, as text.
String cityDateTime(DateTime instant) => dateTime(CityTime.fromInstant(instant));

String cityPeriod(Loc l, DateTime? from, DateTime? to) => from == null && to == null
    ? l['hmNoLimit']
    : '${from == null ? '…' : cityDateTime(from)} – ${to == null ? '…' : cityDateTime(to)}';

/// The instant of a wall clock picked for the service city.
DateTime cityInstant(DateTime wall) =>
    DateTime.utc(wall.year, wall.month, wall.day, wall.hour, wall.minute).subtract(CityTime.offset);

/// Start and end of a publication period, picked and shown on the service city's clock. The values are UTC instants.
/// The fields are read-only text fields, so the unsaved-changes guard sees a changed period.
class PublicationWindow extends StatelessWidget {
  const PublicationWindow({
    super.key,
    required this.keyPrefix,
    required this.startsAt,
    required this.endsAt,
    required this.onChanged,
    this.required = false,
    this.enabled = true,
  });

  final String keyPrefix;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final void Function(DateTime? from, DateTime? to) onChanged;

  /// Both ends must be set.
  final bool required;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final offset = CityTime.offset;
    final sign = offset.isNegative ? '-' : '+';
    final note = l['hmCityClock'].replaceAll('{offset}', '$sign${offset.inHours.abs()}');
    final error = !homePeriodValid(startsAt, endsAt)
        ? l['hmPeriodInvalid']
        : required && (startsAt == null || endsAt == null)
        ? l['hmPeriodRequired']
        : null;
    Widget field(String end, DateTime? value, ValueChanged<DateTime?> set, {String? error}) => _InstantField(
      key: Key('$keyPrefix-$end'),
      clearKey: Key('$keyPrefix-$end-clear'),
      label: l[end == 'start' ? 'hmStart' : 'hmEnd'],
      value: value,
      enabled: enabled,
      error: error,
      onChanged: set,
    );
    final from = field('start', startsAt, (v) => onChanged(v, endsAt));
    final to = field('end', endsAt, (v) => onChanged(startsAt, v), error: error);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) => box.maxWidth >= 520
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: from),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(child: to),
                  ],
                )
              : Column(children: [from, const SizedBox(height: ZSpace.sm + ZSpace.xs), to]),
        ),
        Padding(
          padding: const EdgeInsets.only(top: ZSpace.xs),
          child: Text(note, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
        ),
      ],
    );
  }
}

class _InstantField extends StatefulWidget {
  const _InstantField({
    super.key,
    required this.clearKey,
    required this.label,
    required this.value,
    required this.enabled,
    required this.error,
    required this.onChanged,
  });
  final Key clearKey;
  final String label;
  final DateTime? value;
  final bool enabled;
  final String? error;
  final ValueChanged<DateTime?> onChanged;

  @override
  State<_InstantField> createState() => _InstantFieldState();
}

class _InstantFieldState extends State<_InstantField> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final current = widget.value == null ? CityTime.now() : CityTime.fromInstant(widget.value!);
    final day = await showDatePicker(context: context, initialDate: current, firstDate: DateTime(2024), lastDate: DateTime(2100));
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(current));
    if (time == null || !mounted) return;
    widget.onChanged(cityInstant(DateTime(day.year, day.month, day.day, time.hour, time.minute)));
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final value = widget.value;
    final text = value == null ? l['hmNotSet'] : cityDateTime(value);
    if (_text.text != text) _text.text = text;
    return TextField(
      controller: _text,
      readOnly: true,
      enabled: widget.enabled,
      onTap: widget.enabled ? _pick : null,
      decoration: InputDecoration(
        labelText: widget.label,
        isDense: true,
        errorText: widget.error,
        errorMaxLines: 2,
        suffixIcon: value == null || !widget.enabled
            ? const Icon(Icons.event_outlined)
            : IconButton(
                key: widget.clearKey,
                tooltip: l['hmClear'],
                onPressed: () => widget.onChanged(null),
                icon: const Icon(Icons.close),
              ),
      ),
    );
  }
}
