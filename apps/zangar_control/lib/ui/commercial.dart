import '../admin/access_scope.dart';
import '../admin/access.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'strings.dart';
import '../disputes/disputes_api.dart';

String _label(BuildContext context, String ru, String kk, String en) =>
    switch (Localizations.localeOf(context).languageCode) {
      'kk' => kk,
      'en' => en,
      _ => ru,
    };
String commercialTitle(BuildContext c) => _label(
  c,
  'Сверка и тарифы',
  'Салыстыру және тарифтер',
  'Reconciliation & rates',
);

class CommercialPage extends StatefulWidget {
  const CommercialPage({super.key, required this.api});
  final HttpControlOrdersApi api;
  @override
  State<CommercialPage> createState() => _CommercialState();
}

class _CommercialState extends State<CommercialPage> {
  String t(String ru, String kk, String en) => _label(context, ru, kk, en);
  String day(DateTime d) => d.toIso8601String().substring(0, 10);
  final fields = <String, String>{};
  String tier = 'global';
  bool enabled = true, busy = false;
  late Future<List<Map<String, dynamic>>> history = widget.api.rules();
  late Future<Map<String, dynamic>> report = widget.api.report(query());
  String requestId = HttpDisputesApi.requestUuid();
  Map<String, String> query() => {
    'from': day(DateTime.now().subtract(const Duration(days: 29))),
    'to': day(DateTime.now()),
    for (final k in ['from', 'to', 'partnerId', 'categoryId', 'city', 'status'])
      if (fields[k]?.isNotEmpty == true) k: fields[k]!,
  };
  Widget input(String k, String label, {String? initial}) => SizedBox(
    width: 250,
    child: TextFormField(
      key: ValueKey(k),
      initialValue: initial ?? fields[k],
      enabled: !busy,
      decoration: InputDecoration(labelText: label),
      onChanged: (v) {
        fields[k] = v.trim();
        requestId = HttpDisputesApi.requestUuid();
      },
    ),
  );
  Widget group(List<Widget> widgets) =>
      Wrap(spacing: ZSpace.md, runSpacing: ZSpace.md, children: widgets);
  Widget retry(VoidCallback action) => TextButton(
    onPressed: action,
    child: Text(t('Ошибка. Повторить', 'Қате. Қайталау', 'Error. Retry')),
  );
  void refresh() => setState(() { report = widget.api.report(query()); });
  Future<void> save() async {
    setState(() => busy = true);
    try {
      final temporary = tier == 'promo' || tier == 'grace';
      if (temporary &&
          ![
            'partnerId',
            'city',
            'categoryId',
          ].any((k) => fields['rule$k']?.isNotEmpty == true)) {
        final all = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(
              t(
                'Применить ко всем партнёрам?',
                'Барлық серіктестерге қолдану керек пе?',
                'Apply to all partners?',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(MaterialLocalizations.of(c).okButtonLabel),
              ),
            ],
          ),
        );
        if (all != true || !mounted) return;
      }
      final payload = <String, dynamic>{
        'tier': tier,
        'enabled': enabled,
        'requestId': requestId,
        'bps': tier == 'grace' ? 0 : int.parse(fields['bps'] ?? ''),
        'reason': fields['reason'],
        'startsAt': DateTime.parse(fields['start'] ?? '')
            .toUtc()
            .toIso8601String(),
        if (fields['end']?.isNotEmpty == true)
          'endsAt': DateTime.parse(fields['end']!).toUtc().toIso8601String(),
        for (final k in ['partnerId', 'categoryId', 'city'])
          if ((temporary || k.startsWith(tier)) &&
              fields['rule$k']?.isNotEmpty == true)
            k: fields['rule$k'],
      };
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(t('Подтвердить тариф', 'Тарифті растау', 'Confirm rate')),
          content: SingleChildScrollView(child: Text(summary(payload))),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(MaterialLocalizations.of(c).okButtonLabel),
            ),
          ],
        ),
      );
      if (ok != true) return;
      await widget.api.saveRule(payload);
      requestId = HttpDisputesApi.requestUuid();
      if (mounted) setState(() { history = widget.api.rules(); });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Не сохранено. Проверьте поля и права',
                'Сақталмады. Деректер мен рұқсатты тексеріңіз',
                'Save failed. Check fields and permissions',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// The rule being saved, in the operator's words; times are shown as sent (UTC).
  String summary(Map<String, dynamic> rule) {
    final bps = rule['bps'] as int;
    final lines = {
      t('Тариф', 'Тариф', 'Rate type'): tierNames()[rule['tier']],
      t('Ставка', 'Мөлшерлеме', 'Rate'): '$bps bps (${(bps / 100).toStringAsFixed(2)}%)',
      t('Действует', 'Белсенді', 'Enabled'): rule['enabled'] == true ? t('Да', 'Иә', 'Yes') : t('Нет', 'Жоқ', 'No'),
      t('Компания UUID', 'Компания UUID', 'Company UUID'): rule['partnerId'],
      t('Категория UUID', 'Санат UUID', 'Category UUID'): rule['categoryId'],
      t('Код города', 'Қала коды', 'City code'): rule['city'],
      t('Начало, UTC', 'Басталуы, UTC', 'Start, UTC'): rule['startsAt'],
      t('Конец, UTC', 'Аяқталуы, UTC', 'End, UTC'): rule['endsAt'],
      t('Причина', 'Себебі', 'Reason'): rule['reason'],
    };
    return [
      for (final e in lines.entries)
        if (e.value != null) '${e.key}: ${e.value}',
    ].join('\n');
  }

  Map<String, String> tierNames() => {
    'global': t('По умолчанию', 'Әдепкі', 'Default'),
    'home-services': 'Home Services',
    'city': t('Код города', 'Қала коды', 'City code'),
    'category': t('Категория UUID', 'Санат UUID', 'Category UUID'),
    'partner': t('Компания UUID', 'Компания UUID', 'Company UUID'),
    'promo': t('Акция', 'Акция', 'Promotion'),
    'grace': t('Льгота', 'Жеңілдік', 'Grace'),
  };

  @override
  Widget build(BuildContext context) {
    final company = t('Компания UUID', 'Компания UUID', 'Company UUID');
    final category = t('Категория UUID', 'Санат UUID', 'Category UUID');
    final city = t('Код города', 'Қала коды', 'City code');
    final headings = {
      'gmvTenge': 'GMV ₸',
      'refundsTenge': t('Возвраты ₸', 'Қайтарым ₸', 'Refunds ₸'),
      'commissionTenge': 'ZANGAR ₸',
      'payableTenge': t('Начислено ₸', 'Есептелді ₸', 'Accrued ₸'),
      'outstandingTenge': t('К выплате ₸', 'Төлеуге ₸', 'Outstanding ₸'),
      'debtTenge': t('Задолженность ₸', 'Берешек ₸', 'Debt ₸'),
      'transferredTenge': t('Переведено ₸', 'Аударылды ₸', 'Transferred ₸'),
      'acquiringTenge': t('Эквайринг ₸', 'Эквайринг ₸', 'Acquiring ₸'),
      'effectiveBps': t(
        'Эффективная ставка, bps',
        'Тиімді мөлшерлеме, bps',
        'Effective rate, bps',
      ),
      'discrepancies': t('Расхождения', 'Сәйкессіздік', 'Discrepancies'),
    };
    final tiers = tierNames();
    return Scaffold(
      appBar: AppBar(title: Text(commercialTitle(context))),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.lg),
        children: [
          Text(
            t(
              'Home Services · по дате оплаты, Алматы',
              'Home Services · төлем күні, Алматы',
              'Home Services · capture date, Almaty',
            ),
          ),
          group([
            input('from', t('С', 'Бастап', 'From'), initial: query()['from']),
            input('to', t('По', 'Дейін', 'To'), initial: query()['to']),
            input('partnerId', company),
            input('categoryId', category),
            input('city', city),
            input('status', t('Статус', 'Күй', 'Status')),
            FilledButton(
              onPressed: refresh,
              child: Text(t('Применить', 'Қолдану', 'Apply')),
            ),
          ]),
          FutureBuilder(
            future: report,
            builder: (context, s) {
              if (s.hasError) return retry(refresh);
              if (s.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              final data = s.requireData;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  group([
                    for (final e in headings.entries)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(ZSpace.md),
                          child: Text('${e.value}\n${data[e.key] ?? "—"}'),
                        ),
                      ),
                  ]),
                  if ((data['orders'] as List).isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(ZSpace.md),
                      child: Text(
                        t(
                          'За период нет оплат',
                          'Осы кезеңде төлемдер жоқ',
                          'No payments in this period',
                        ),
                      ),
                    ),
                  for (final item in data['orders'] as List)
                    ListTile(
                      title: Text(
                        '${item["orderNumber"]} · ${item["partnerName"]} · ${paymentStatusLabel(Strings.of(context), item["status"] as String)}',
                      ),
                      subtitle: Text(
                        '${item["amountTenge"]} ₸ · ZANGAR ${item["commissionTenge"]} ₸ · ${headings["payableTenge"]} ${item["payableTenge"]} · Δ ${item["discrepancyTenge"]} ₸'
                        '\n${item["provider"] == "mock" ? t("Тест", "Сынақ", "Test") : item["provider"] ?? "—"} · ${headings["outstandingTenge"]} ${item["outstandingTenge"] ?? "—"}'
                        ' · ${headings["debtTenge"]} ${item["debtTenge"] ?? "—"}'
                        ' · ${headings["transferredTenge"]} ${item["transferredTenge"] ?? "—"}',
                      ),
                    ),
                ],
              );
            },
          ),
          const Divider(),
          Text(
            t(
              'Тарифы · 100 bps = 1%',
              'Тарифтер · 100 bps = 1%',
              'Rates · 100 bps = 1%',
            ),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          group([
            DropdownButton<String>(
              value: tier,
              items: [
                for (final e in tiers.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: busy
                  ? null
                  : (v) => setState(() {
                      tier = v!;
                      requestId = HttpDisputesApi.requestUuid();
                    }),
            ),
            if (tier != 'grace') input('bps', 'bps'),
            if (['partner', 'promo', 'grace'].contains(tier))
              input('rulepartnerId', company, initial: fields['rulepartnerId']),
            if (['category', 'promo', 'grace'].contains(tier))
              input(
                'rulecategoryId',
                category,
                initial: fields['rulecategoryId'],
              ),
            if (['city', 'promo', 'grace'].contains(tier))
              input('rulecity', city, initial: fields['rulecity']),
            input(
              'start',
              t('Начало ISO 8601', 'Басталуы ISO 8601', 'Start ISO 8601'),
            ),
            input(
              'end',
              t('Конец ISO 8601', 'Аяқталуы ISO 8601', 'End ISO 8601'),
            ),
            input('reason', t('Причина', 'Себебі', 'Reason')),
          ]),
          SwitchListTile(
            value: enabled,
            title: Text(t('Действует', 'Белсенді', 'Enabled')),
            onChanged: busy
                ? null
                : (v) => setState(() {
                    enabled = v;
                    requestId = HttpDisputesApi.requestUuid();
                  }),
          ),
          if (AccessScope.can(context, Perm.financeWrite))
          FilledButton(
            onPressed: busy ? null : save,
            child: Text(t('Сохранить тариф', 'Тарифті сақтау', 'Save rate')),
          ),
          FutureBuilder(
            future: history,
            builder: (context, s) {
              if (s.hasError) {
                return retry(
                  () => setState(() { history = widget.api.rules(); }),
                );
              }
              if (!s.hasData) return const LinearProgressIndicator();
              if (s.requireData.isEmpty) {
                return Text(t('Нет правил', 'Ережелер жоқ', 'No rules'));
              }
              return Column(
                children: [
                  for (final r in s.requireData)
                    ListTile(
                      leading: Icon(
                        r['enabled'] == true
                            ? Icons.check_circle_outline
                            : Icons.block,
                      ),
                      title: Text(
                        '${tiers[r["tier"]]} · ${r["previousBps"] ?? "—"} → ${r["bps"]} bps',
                      ),
                      subtitle: SelectableText(
                        [
                          r['city'],
                          r['categoryId'],
                          r['partnerId'],
                          r['startsAt'],
                          r['endsAt'],
                          r['actor'],
                          r['recordedAt'],
                          r['reason'],
                        ].whereType<String>().join(' · '),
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
