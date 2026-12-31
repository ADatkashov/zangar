import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';
import 'v31_company_kit.dart';
import 'v31_work_theme.dart';

/// «Период» (BZ-V3-117): two dates, at most a year apart. Null when dismissed.
Future<DateTimeRange?> showPaymentPeriodSheet(BuildContext context, {DateTimeRange? initial}) =>
    showV31Sheet<DateTimeRange>(context, V31WorkTheme(child: _PeriodSheet(initial: initial)));

class _PeriodSheet extends StatefulWidget {
  const _PeriodSheet({this.initial});
  final DateTimeRange? initial;

  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  late DateTime _to = widget.initial?.end ?? DateUtils.dateOnly(DateTime.now());
  late DateTime _from = widget.initial?.start ?? DateTime(_to.year, _to.month);
  bool _tooLong = false;

  Future<void> _pick(bool start) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _from : _to,
      firstDate: DateTime(2020),
      lastDate: DateUtils.dateOnly(DateTime.now()),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _tooLong = false;
      if (start) {
        _from = picked;
        if (_to.isBefore(picked)) _to = picked;
      } else {
        _to = picked;
        if (_from.isAfter(picked)) _from = picked;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final dates = MaterialLocalizations.of(context);
    List<Widget> field(String label, Key key, DateTime value, bool start) => [
      V31FieldLabel(label),
      InkWell(
        key: key,
        borderRadius: BorderRadius.circular(z.radiusControl),
        onTap: () => _pick(start),
        child: InputDecorator(decoration: const InputDecoration(), child: Text(dates.formatCompactDate(value), style: ZV31Text.bodyStrong)),
      ),
    ];
    return V31SheetBody(
      title: s['payPeriod'],
      closeLabel: s['payCancel'],
      subtitle: Text(s['payPeriodLimit']),
      children: [
        ...field(s['payFrom'], const Key('pay-period-from'), _from, true),
        ...field(s['payTo'], const Key('pay-period-to'), _to, false),
        if (_tooLong) ...[const SizedBox(height: 8), Text(s['payPeriodTooLong'], style: ZV31Text.caption.copyWith(color: z.dangerFg))],
        const SizedBox(height: 24),
        FilledButton(
          key: const Key('pay-period-apply'),
          onPressed: () {
            if (_to.difference(_from).inDays > 365) {
              setState(() => _tooLong = true);
              return;
            }
            Navigator.pop(context, DateTimeRange(start: _from, end: _to));
          },
          child: Text(s['payApply'], textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
