import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';
import '../orders/orders_api.dart';
import '../ui/settings/settings_common.dart';
import '../ui/settings/v31_parts.dart';
import '../ui/strings.dart';

String _text(String lang, String ru, String kk, String en) => lang == 'ru'
    ? ru
    : lang == 'kk'
    ? kk
    : en;

String monitoringTitle(String lang) => _text(lang, 'Мониторинг системы', 'Жүйе мониторингі', 'System monitoring');

class MonitoringScreen extends StatefulWidget {
  const MonitoringScreen({super.key, required this.api});
  final HttpControlOrdersApi api;

  @override
  State<MonitoringScreen> createState() => _MonitoringState();
}

class _MonitoringState extends State<MonitoringScreen> {
  late Future<Object?> snapshot = load();

  Future<Object?> load() => controlJson(
    widget.api.send,
    ControlTimeouts.standard,
    () => http.Request('GET', Uri.parse('${widget.api.baseUrl}/api/v1/control/monitoring'))..headers['Accept'] = 'application/json',
  );

  @override
  Widget build(BuildContext context) {
    final lang = Strings.of(context).lang;
    String tr(String ru, String kk, String en) => _text(lang, ru, kk, en);
    final phone = settingsPhone(context);
    return SubpageScaffold(
      title: monitoringTitle(lang),
      back: true,
      body: FutureBuilder<Object?>(
        future: snapshot,
        builder: (context, result) {
          if (result.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = result.data as Map<String, dynamic>?;
          final values = data?['values'] as Map<String, dynamic>? ?? {};
          final missing = data?['configured'] == false ? tr('Не настроено', 'Бапталмаған', 'Not configured') : tr('Нет данных', 'Дерек жоқ', 'Unknown');
          String status(String key) => switch (values[key]) {
            1 => tr('Работает', 'Жұмыс істейді', 'Healthy'),
            0 => tr('Недоступно', 'Қолжетімсіз', 'Unavailable'),
            _ => missing,
          };
          String number(String key, int decimals, String unit) => values[key] is num ? '${(values[key] as num).toStringAsFixed(decimals)}$unit' : missing;
          String overview() {
            if ((values['critical'] as num? ?? 0) > 0) {
              return tr('Критическое состояние', 'Критикалық күй', 'Critical');
            }
            if ((values['warning'] as num? ?? 0) > 0) {
              return tr('Есть отклонения', 'Ауытқулар бар', 'Degraded');
            }
            const sources = ['home', 'beauty', 'identity', 'bff', 'db'];
            if (sources.any((key) => values[key] == 0)) {
              return tr('Есть отклонения', 'Ауытқулар бар', 'Degraded');
            }
            return sources.every((key) => values[key] == 1) && values['critical'] == 0 && values['warning'] == 0 ? status('home') : missing;
          }

          final rows = {
            tr('Состояние источников', 'Көздердің күйі', 'Source health'): overview(),
            'Home Services': status('home'),
            'Beauty': status('beauty'),
            'Keycloak': status('identity'),
            'Control BFF': status('bff'),
            'PostgreSQL': status('db'),
          };
          String slo(String key) {
            final availability = values['avail_$key'], budget = values['budget_$key'];
            if (availability is! num || budget is! num) return missing;
            final percent = budget < 1 ? '<1%' : '${budget.floor()}%';
            final left = budget > 0
                ? tr('остаток бюджета ошибок $percent', 'қате бюджетінің қалдығы $percent', 'error budget left $percent')
                : tr('бюджет ошибок исчерпан', 'қате бюджеті таусылды', 'error budget spent');
            return '${availability.toStringAsFixed(3)}% · $left';
          }

          final operations = {
            'API p95 · 5 min': number('p95', 3, ' s'),
            'WebSocket · ${tr('соединения', 'қосылымдар', 'connections')}': number('sessions', 0, ''),
            'Realtime · PostgreSQL LISTEN': status('listener'),
            tr('Очередь Push', 'Push кезегі', 'Push queue'): number('queue', 0, ''),
            tr('Возраст очереди', 'Кезек жасы', 'Oldest pending'): number('outbox', 0, ' s'),
            tr('Ошибки Push за 15 мин', '15 минуттағы Push қателері', 'Push failures · 15 min'): number('push', 0, ''),
            tr('Ошибки SMS за 15 мин', '15 минуттағы SMS қателері', 'SMS failures · 15 min'): number('sms', 0, ''),
            tr('Внешние сервисы', 'Сыртқы сервистер', 'External providers'): status('providers'),
            tr('Активные оповещения', 'Белсенді ескертулер', 'Firing alerts'): number('alerts', 0, ''),
            tr('Доступность метрик Home за сутки', 'Home метрикаларының тәуліктік қолжетімділігі', 'Home scrape availability · 24 h'): number('day', 2, '%'),
          };
          Widget group(String title, Map<String, String> entries) {
            final tiles = Column(
              children: [
                for (final row in entries.entries)
                  if (phone)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: V31ListRow(title: row.key, subtitle: row.value),
                    )
                  else
                    ListTile(contentPadding: EdgeInsets.zero, title: Text(row.key), subtitle: Text(row.value)),
              ],
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: ZSpace.md),
                // The phone frame 9647:597301 draws the rows without a card.
                phone ? tiles : ZCard(child: tiles),
                const SizedBox(height: ZSpace.md),
              ],
            );
          }

          final list = ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              group(tr('Доступность источников метрик', 'Метрика көздерінің қолжетімділігі', 'Metric source availability'), rows),
              group(tr('Операции', 'Операциялар', 'Operations'), operations),
              group(tr('SLO доступности 99,9% · до 30 дней', 'Қолжетімділік SLO 99,9% · 30 күнге дейін', 'Availability SLO 99.9% · up to 30 days'), {
                'Home Services': slo('home'),
                'Beauty': slo('beauty'),
                'Control BFF': slo('bff'),
                'Feature flags': slo('flags'),
                'Platform Core': slo('core'),
              }),
              group(tr('Сбои приложений за 15 мин', '15 минуттағы қолданба ақаулары', 'App crashes · 15 min'), {
                for (final app in ['client', 'business', 'pro', 'control']) 'ZANGAR ${app[0].toUpperCase()}${app.substring(1)}': number(app, 0, ''),
              }),
              // A phone refreshes by pulling down.
              if (!phone)
                TextButton.icon(
                  onPressed: () => setState(() {
                    snapshot = load();
                  }),
                  icon: const Icon(Icons.refresh),
                  label: Text(tr('Обновить', 'Жаңарту', 'Refresh')),
                ),
            ],
          );
          if (!phone) return list;
          return RefreshIndicator(
            onRefresh: () async {
              final next = load();
              setState(() {
                snapshot = next;
              });
              await next;
            },
            child: list,
          );
        },
      ),
    );
  }
}
