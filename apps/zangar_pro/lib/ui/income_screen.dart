import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_screen.dart';
import 'income_week.dart';
import 'load_error_state.dart';
import 'pro_kit.dart';
import 'review_art.dart';
import 'strings.dart';

/// A completed order whose payment a person has confirmed.
class _Operation {
  const _Operation(this.job, this.payment, this.at);
  final Job job;
  final Payment payment;
  final DateTime at;

  /// What stayed with the company: a confirmed return is taken off.
  int get amount => payment.amountTenge - payment.refundedTenge;
}

class _Income {
  const _Income(this.operations, this.truncated);

  /// Confirmed payments, latest first.
  final List<_Operation> operations;
  final bool truncated;
}

/// «Доход» (Figma V3.1 `127:203630`): one month of the specialist's own completed orders and their direct payments.
/// The server has no payout or commission data for a specialist, so neither is shown.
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

  /// How many months back from the current one is shown.
  int _back = 0;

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
        if (p == null || !answers[i].paid) continue;
        operations.add(_Operation(batch[i], p, p.confirmedAt ?? batch[i].slot));
      }
    }
    operations.sort((a, b) => b.at.compareTo(a.at));
    return _Income(operations, completed.length > recent.length);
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
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: _content(income)),
    );
  }

  List<Widget> _content(_Income income) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final now = CityTime.now();
    final shown = DateTime(now.year, now.month - _back);
    final month = [
      for (final o in income.operations)
        if (o.at.year == shown.year && o.at.month == shown.month) o,
    ];
    final hasEarlier = income.operations.any((o) => o.at.isBefore(shown));
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return [
      _monthRow(s, shown, hasEarlier),
      const SizedBox(height: 8),
      if (month.isEmpty) ...[
        const Center(child: IncomeWalletArt()),
        const SizedBox(height: 32),
        Text(
          s['incomeEmptyTitle'],
          textAlign: TextAlign.center,
          style: ZV31Text.section.copyWith(color: z.ink),
        ),
        const SizedBox(height: 12),
        Text(
          s['incomeEmpty'],
          textAlign: TextAlign.center,
          style: ZV31Text.body.copyWith(color: z.inkMuted),
        ),
      ] else ...[
        Text(s['incomeConfirmed'], style: muted),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            ProKit.money(month.fold(0, (a, o) => a + o.amount)),
            key: const Key('income-total'),
            style: ZV31Text.display.copyWith(color: z.ink),
          ),
        ),
        const SizedBox(height: 8),
        Text(s['incomeNote'], style: muted),
        const SizedBox(height: 16),
        _week(income, s, shown),
        const SizedBox(height: 20),
        Semantics(
          header: true,
          child: Text(s['incomeOperations'], style: ZV31Text.section.copyWith(color: z.ink)),
        ),
        const SizedBox(height: 16),
        for (final (i, o) in month.indexed) ...[if (i > 0) const SizedBox(height: 8), _operation(o, s)],
      ],
      if (income.truncated) ...[const SizedBox(height: 16), _notice(s['incomeLimited'], z)],
    ];
  }

  Widget _monthRow(Strings s, DateTime shown, bool hasEarlier) {
    final z = ZV31.of(context);
    final name = monthLabel(s.lang, shown);
    Widget arrow(Key key, String label, VoidCallback? onPressed, {required bool back}) => IconButton(
      key: key,
      tooltip: label,
      onPressed: onPressed,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      icon: Transform.flip(
        flipX: back,
        child: ZV31Icon(ZV31Glyph.chevronRight, size: 24, color: onPressed == null ? z.disabledInk : z.ink),
      ),
    );
    return Row(
      children: [
        arrow(
          const Key('income-prev'),
          s['incomePrevMonth'],
          hasEarlier ? () => setState(() => _back++) : null,
          back: true,
        ),
        Expanded(
          child: Text(
            // The year is only said when it is not the current one.
            shown.year == CityTime.now().year ? name.substring(0, name.lastIndexOf(' ')) : name,
            key: const Key('income-month'),
            textAlign: TextAlign.center,
            style: ZV31Text.section.copyWith(color: z.ink),
          ),
        ),
        arrow(
          const Key('income-next'),
          s['incomeNextMonth'],
          _back > 0 ? () => setState(() => _back--) : null,
          back: false,
        ),
      ],
    );
  }

  /// Seven days ending today, or on the last day of an earlier month.
  Widget _week(_Income income, Strings s, DateTime shown) {
    final now = CityTime.now();
    final last = _back == 0 ? DateTime(now.year, now.month, now.day) : DateTime(shown.year, shown.month + 1, 0);
    final sums = List<int>.filled(7, 0);
    for (final o in income.operations) {
      final ago = last.difference(DateTime(o.at.year, o.at.month, o.at.day)).inDays;
      if (ago >= 0 && ago < 7) sums[6 - ago] += o.amount;
    }
    return IncomeWeek(
      sums: sums,
      last: last,
      lang: s.lang,
      label: '${s['incomeDynamics']}: ${ProKit.money(sums.fold(0, (a, b) => a + b))}',
    );
  }

  Widget _operation(_Operation o, Strings s) {
    final how = switch (o.payment.status) {
      PaymentStatus.refunded => s['payRefundedTitle'],
      PaymentStatus.partiallyRefunded => s['payPartlyRefundedTitle'],
      _ => o.payment.method == null ? null : s['payMethod_${o.payment.method!.wire}'],
    };
    final date = [formatDay(s.lang, o.at), ?how].join(' · ');
    // With large text the amount goes under the title: beside it, it would break the service name mid-word.
    return LayoutBuilder(
      builder: (context, box) {
        final narrow = box.maxWidth < 240 * MediaQuery.textScalerOf(context).scale(1);
        return ZV31ListRow(
          key: Key('income-${o.job.id}'),
          title: o.job.serviceTitle,
          subtitle: narrow ? '${ProKit.money(o.amount)}\n$date' : date,
          trailing: narrow ? null : ProKit.money(o.amount),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => JobScreen(job: o.job, api: widget.api),
            ),
          ),
        );
      },
    );
  }

  Widget _notice(String text, ZV31 z) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ZV31Icon(ZV31Glyph.info, size: 20, color: z.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
        ),
      ],
    ),
  );
}
