import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import '../payments/orders_payments.dart';
import 'payments_screen.dart';
import 'strings.dart';

String _percent(int? bps) {
  if (bps == null) return '—';
  final digits = bps.toString().padLeft(3, '0');
  final whole = digits.substring(0, digits.length - 2);
  final fraction = digits
      .substring(digits.length - 2)
      .replaceFirst(RegExp(r'0+$'), '');
  return fraction.isEmpty ? '$whole%' : '$whole.$fraction%';
}

String _label(BuildContext context, String ru, String kk, String en) =>
    switch (Localizations.localeOf(context).languageCode) {
      'kk' => kk,
      'en' => en,
      _ => ru,
    };
String _title(BuildContext context) =>
    _label(context, 'Финансы компании', 'Компания қаржысы', 'Company finances');

/// Opens payments and finance: the direct-payment screen, or the settlement report in online mode.
Future<void> openCompanyPayments(BuildContext context, HttpOrdersApi api) => Navigator.of(context).push(
  MaterialPageRoute<void>(builder: (_) => PaymentsScreen(api: paymentsOf(api)!, onlineBuilder: (_) => CompanyFinance(api: api))),
);

/// Entry from the overview.
class FinanceLink extends StatelessWidget {
  const FinanceLink({super.key, required this.api});
  final HttpOrdersApi api;
  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.account_balance_wallet_outlined),
    label: Text(Strings.of(context)['payHubTitle']),
    onPressed: () => openCompanyPayments(context, api),
  );
}

class CompanyFinance extends StatefulWidget {
  const CompanyFinance({super.key, required this.api});
  final HttpOrdersApi api;
  @override
  State<CompanyFinance> createState() => _CompanyState();
}

class _CompanyState extends State<CompanyFinance> {
  String t(String ru, String kk, String en) => _label(context, ru, kk, en);
  DateTimeRange period = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 29)),
    end: DateTime.now(),
  );
  String day(DateTime d) => d.toIso8601String().substring(0, 10);
  late Future<Map<String, dynamic>> data = load();
  Future<Map<String, dynamic>> load() =>
      widget.api.report(day(period.start), day(period.end));
  Future<void> choose() async {
    final next = await showDateRangePicker(
      context: context,
      initialDateRange: period,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (next == null || !mounted) return;
    if (next.duration.inDays > 365) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('До 366 дней', '366 күнге дейін', 'Up to 366 days')),
        ),
      );
      return;
    }
    setState(() {
      period = next;
      data = load();
    });
  }

  Widget line(String label, dynamic amount) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: ZSpace.md,
      children: [
        Text(label),
        Text(
          amount == null ? '—' : '$amount ₸',
          style: Theme.of(context).textTheme.titleSmall,
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final payable = t('К выплате', 'Төлеуге', 'Payable');
    final refunds = t('Возвраты', 'Қайтарымдар', 'Refunds');
    return Scaffold(
      appBar: AppBar(title: Text(_title(context))),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.date_range),
            onPressed: choose,
            label: Text('${day(period.start)} – ${day(period.end)}'),
          ),
          Text(
            t(
              'По дате оплаты в Алматы, с учётом последующих возвратов',
              'Алматыдағы төлем күні бойынша, кейінгі қайтарымдарды ескере отырып',
              'By Almaty payment date, including subsequent refunds',
            ),
          ),
          FutureBuilder(
            future: data,
            builder: (context, s) {
              if (s.hasError) {
                return TextButton(
                  onPressed: () => setState(() => data = load()),
                  child: Text(
                    t(
                      'Не удалось загрузить. Повторить',
                      'Жүктеу қатесі. Қайталау',
                      'Could not load. Retry',
                    ),
                  ),
                );
              }
              if (s.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              final d = s.requireData;
              final orders = d['orders'] as List;
              final rates = (d['currentTerms'] as List?) ?? const [];
              final terms = ExpansionTile(
                title: Text(
                  t(
                    'Действующие условия',
                    'Қолданыстағы шарттар',
                    'Current terms',
                  ),
                ),
                children: [
                  if (rates.isEmpty)
                    Text(
                      t(
                        'Нет активных услуг',
                        'Белсенді қызметтер жоқ',
                        'No active services',
                      ),
                    ),
                  for (final r in rates)
                    ListTile(
                      title: Text('${r["title"]} · ${r["city"]}'),
                      subtitle: r['endsAt'] == null
                          ? null
                          : Text(
                              '${t("До", "Дейін", "Until")} ${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(r["endsAt"] as String).toLocal())}',
                            ),
                      trailing: Text(_percent(r['bps'] as int?)),
                    ),
                ],
              );
              if (orders.isEmpty) {
                return Column(
                  children: [
                    terms,
                    Text(
                      t(
                        'За период нет оплат',
                        'Осы кезеңде төлемдер жоқ',
                        'No payments in this period',
                      ),
                    ),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(ZSpace.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          line(
                            t('Оборот', 'Айналым', 'Turnover'),
                            d['gmvTenge'],
                          ),
                          if (orders.any((o) => o['provider'] == 'mock'))
                            Text(
                              t(
                                'Включены тестовые операции',
                                'Сынақ операциялары бар',
                                'Includes test transactions',
                              ),
                            ),
                          line(refunds, d['refundsTenge']),
                          line('ZANGAR', d['commissionTenge']),
                          line(
                            payable,
                            d['outstandingTenge'] ?? d['payableTenge'],
                          ),
                          if ((d['debtTenge'] ?? 0) > 0)
                            line(
                              t('Задолженность', 'Берешек', 'Balance owed'),
                              d['debtTenge'],
                            ),
                          line(
                            t('Переведено', 'Аударылды', 'Transferred'),
                            d['transferredTenge'],
                          ),
                          if (d['transferredTenge'] == null)
                            Text(
                              t(
                                'Переводы не подтверждены',
                                'Аударым расталмады',
                                'Transfers unconfirmed',
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  terms,
                  for (final o in orders)
                    Card(
                      child: ExpansionTile(
                        title: Text(
                          '${o["orderNumber"] ?? o["orderId"]} · ${o["amountTenge"]} ₸',
                        ),
                        subtitle: Text(
                          '$payable · ${o["outstandingTenge"] ?? o["payableTenge"]} ₸',
                        ),
                        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                        childrenPadding: const EdgeInsets.all(ZSpace.md),
                        children: [
                          Text(
                            MaterialLocalizations.of(context).formatMediumDate(
                              DateTime.parse(o['capturedAt'] as String)
                                  .toLocal(),
                            ),
                          ),
                          line(
                            t(
                              'Стоимость услуги',
                              'Қызмет құны',
                              'Service price',
                            ),
                            o['amountTenge'],
                          ),
                          line(refunds, o['refundedTenge']),
                          line(
                            'ZANGAR · ${_percent(o["bps"] as int?)}',
                            o['commissionTenge'],
                          ),
                          line(
                            t(
                              'Сторно начисления',
                              'Есептеуді түзету',
                              'Accrual reversal',
                            ),
                            o['adjustmentTenge'],
                          ),
                          if (o['transferredTenge'] != null)
                            line(
                              o['provider'] == 'mock'
                                  ? t(
                                      'Тестовый перевод',
                                      'Сынақ аударымы',
                                      'Test transfer',
                                    )
                                  : t('Переведено', 'Аударылды', 'Transferred'),
                              o['transferredTenge'],
                            ),
                          line(
                            payable,
                            o['outstandingTenge'] ?? o['payableTenge'],
                          ),
                          if ((o['debtTenge'] ?? 0) > 0)
                            line(
                              t('Задолженность', 'Берешек', 'Balance owed'),
                              o['debtTenge'],
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
