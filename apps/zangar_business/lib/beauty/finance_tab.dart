import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_screen.dart';

/// Payments per booking. The server has no period totals or analytics, so none are computed here.
class FinanceTab extends StatefulWidget {
  const FinanceTab({super.key, required this.api});
  final BeautyApi api;

  @override
  State<FinanceTab> createState() => _FinanceTabState();
}

class _FinanceTabState extends State<FinanceTab> {
  static const _states = ['processing', 'succeeded', 'disputed'];
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['navFinance'],
      pills: BeautyPills(
        labels: [s['fAll'], s['toCheck'], s['p_succeeded'], s['p_disputed']],
        selected: _filter,
        onSelected: (i) => setState(() => _filter = i),
      ),
      body: BeautyLoad<List<Appointment>>(
        load: widget.api.appointments,
        builder: (context, all, reload) {
          final paid = all
              .where((v) => _filter == 0 ? _states.contains(v.paymentStatus) : v.paymentStatus == _states[_filter - 1])
              .toList()
            ..sort((a, b) => b.start.compareTo(a.start));
          return BeautyList(children: [
            BeautyNote(s['financeNote']),
            if (paid.isEmpty)
              SizedBox(height: 300, child: ZEmptyState(title: s['noPayments']))
            else
              BeautyRows(children: [
                for (final v in paid)
                  BeautyRow(
                    key: Key('payment-${v.id}'),
                    icon: Icons.payments_outlined,
                    title: v.number,
                    subtitle:
                        '${v.paymentMethod == null ? '' : '${s['m_${v.paymentMethod}']} · '}${MaterialLocalizations.of(context).formatShortMonthDay(v.start)}',
                    trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(money(v.price), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      BeautyChip(s['p_${v.paymentStatus}'], statusColors(context, v.paymentStatus)),
                    ]),
                    onTap: () async {
                      await Navigator.of(context)
                          .push(MaterialPageRoute<void>(builder: (_) => BookingScreen(api: widget.api, id: v.id)));
                      await reload();
                    },
                  ),
              ]),
          ]);
        },
      ),
    );
  }
}
