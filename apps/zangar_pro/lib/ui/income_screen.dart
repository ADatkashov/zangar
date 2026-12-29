import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_screen.dart';
import 'load_error_state.dart';
import 'pro_kit.dart';
import 'strings.dart';
import 'week_bars.dart';

/// A completed order whose payment a person has confirmed.
class _Operation {
  const _Operation(this.job, this.amount, this.at);
  final Job job;
  final int amount;
  final DateTime at;
}

class _Income {
  const _Income(this.operations, this.completedThisMonth, this.truncated);

  /// Confirmed payments, latest first.
  final List<_Operation> operations;
  final int completedThisMonth;
  final bool truncated;
}

/// «Доход» (Design V2): built from the specialist's own completed orders and their direct payments. The server has no
/// payout or commission data for a specialist, so neither is shown.
class IncomeScreen extends StatefulWidget {
  const IncomeScreen({super.key, required this.api});
  final JobsApi api;

  /// One payment request per order, so only the latest ones are read.
  static const maxOrders = 40;

  @override
  State<IncomeScreen> createState() => _IncomeScreenState();
}

class _IncomeScreenState extends State<IncomeScreen> {
  _Income? _income;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final income = await _read();
      if (!mounted) return;
      setState(() {
        _income = income;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      showRefreshFailed(context, e, _income);
      setState(() => _error = e);
    }
  }

  Future<_Income> _read() async {
    final completed = [
      for (final j in await widget.api.list())
        if (j.status == JobStatus.completed) j,
    ]..sort((a, b) => b.slot.compareTo(a.slot));
    final recent = completed.take(IncomeScreen.maxOrders).toList();
    final payments = jobPaymentsOf(widget.api);
    final operations = <_Operation>[];
    for (var from = 0; payments != null && from < recent.length; from += 5) {
      final batch = recent.skip(from).take(5).toList();
      final answers = await Future.wait([for (final j in batch) payments.payment(j.id)]);
      for (var i = 0; i < batch.length; i++) {
        final p = answers[i].payment;
        if (p == null || p.status != PaymentStatus.succeeded) continue;
        operations.add(_Operation(batch[i], p.amountTenge - p.refundedTenge, p.confirmedAt ?? batch[i].slot));
      }
    }
    operations.sort((a, b) => b.at.compareTo(a.at));
    final now = CityTime.now();
    return _Income(
      operations,
      completed.where((j) => j.slot.year == now.year && j.slot.month == now.month).length,
      completed.length > recent.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final income = _income;
    if (income == null) {
      final error = _error;
      if (error == null) return const Center(child: CircularProgressIndicator());
      return ProLoadErrorState(error: error, onRetry: _load);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: _content(income)),
    );
  }

  List<Widget> _content(_Income income) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final now = CityTime.now();
    final month = [
      for (final o in income.operations)
        if (o.at.year == now.year && o.at.month == now.month) o,
    ];
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(
        text,
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: z.ink),
      ),
    );
    return [
      Text(
        s['incomeTitle'],
        style: TextStyle(fontFamily: 'Manrope', fontSize: 24, fontWeight: FontWeight.w800, color: z.ink),
      ),
      const SizedBox(height: 12),
      _Hero(total: month.fold(0, (a, o) => a + o.amount), month: monthLabel(s.lang, now)),
      heading(s['incomeOverview']),
      Row(
        children: [
          Expanded(child: _Metric(s['incomeOperations'], '${month.length}', s['incomeOperationsHint'])),
          const SizedBox(width: 10),
          Expanded(child: _Metric(s['incomeCompleted'], '${income.completedThisMonth}', monthLabel(s.lang, now))),
        ],
      ),
      heading(s['incomeDynamics']),
      _Card(child: _week(income, s)),
      heading(s['incomeOperations']),
      if (month.isEmpty) Text(s['incomeEmpty'], style: TextStyle(color: z.muted)),
      for (final o in month) _operation(o, s, z),
      const SizedBox(height: 12),
      Text(s['incomeNote'], style: TextStyle(fontSize: 12.5, color: z.muted)),
      if (income.truncated) Text(s['incomeLimited'], style: TextStyle(fontSize: 12.5, color: z.muted)),
    ];
  }

  Widget _week(_Income income, Strings s) {
    final now = CityTime.now();
    final sums = List<int>.filled(7, 0);
    for (final o in income.operations) {
      final day = DateTime(o.at.year, o.at.month, o.at.day);
      final diff = day.difference(DateTime(now.year, now.month, now.day - now.weekday + 1)).inDays;
      if (diff >= 0 && diff < 7) sums[diff] += o.amount;
    }
    return WeekBars(
      sums: sums,
      total: ProKit.money(sums.fold(0, (a, b) => a + b)),
      lang: s.lang,
      label: s['incomeDynamics'],
    );
  }

  Widget _operation(_Operation o, Strings s, ZangarColors z) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: _Card(
      padding: EdgeInsets.zero,
      child: ListTile(
        key: Key('income-${o.job.id}'),
        leading: Icon(Icons.receipt_long_outlined, color: z.primary),
        title: Text(
          o.job.serviceTitle,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: z.ink),
        ),
        subtitle: Text('${ProKit.money(o.amount)} · ${formatDayLong(s.lang, o.at)}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => JobScreen(job: o.job, api: widget.api),
          ),
        ),
      ),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(14)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Material(
      color: z.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: z.outline),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.hint);
  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return _Card(
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 12, color: z.muted)),
            Text(
              value,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: z.ink),
            ),
            Text(hint, style: TextStyle(fontSize: 11.5, color: z.muted)),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.total, required this.month});
  final int total;
  final String month;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final soft = TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: .76));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(colors: ZHomeColors.light.bannerGradient),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['incomeConfirmed'], style: soft),
          Text(
            ProKit.money(total),
            key: const Key('income-total'),
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          Text('$month · ${s['incomeDirect']}', style: soft),
        ],
      ),
    );
  }
}
