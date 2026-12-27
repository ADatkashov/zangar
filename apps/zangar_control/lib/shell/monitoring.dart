import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';
import '../orders/orders_api.dart';
import '../ui/strings.dart';

String _text(String lang, String ru, String kk, String en) =>
    lang == 'ru' ? ru : lang == 'kk' ? kk : en;

String monitoringTitle(String lang) =>
    _text(lang, 'Мониторинг системы', 'Жүйе мониторингі', 'System monitoring');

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
    () => http.Request('GET', Uri.parse('${widget.api.baseUrl}/api/v1/control/monitoring'))
      ..headers['Accept'] = 'application/json',
  );

  @override
  Widget build(BuildContext context) {
    final lang = Strings.of(context).lang;
    String tr(String ru, String kk, String en) => _text(lang, ru, kk, en);
    return Scaffold(
      appBar: AppBar(title: Text(monitoringTitle(lang))),
      body: FutureBuilder<Object?>(
        future: snapshot,
        builder: (context, result) {
          if (result.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = result.data as Map<String, dynamic>?;
          final values = data?['values'] as Map<String, dynamic>? ?? {};
          final missing = data?['configured'] == false
              ? tr('Не настроено', 'Бапталмаған', 'Not configured')
              : tr('Нет данных', 'Дерек жоқ', 'Unknown');
          String status(String key) => switch (values[key]) {
            1 => tr('Работает', 'Жұмыс істейді', 'Healthy'),
            0 => tr('Недоступно', 'Қолжетімсіз', 'Unavailable'),
            _ => missing,
          };
          String number(String key, int decimals, String unit) =>
              values[key] is num ? '${(values[key] as num).toStringAsFixed(decimals)}$unit' : missing;
          final rows = {
            'Home Services': status('home'),
            'Beauty': status('beauty'),
            'Keycloak': status('identity'),
            'Control BFF': status('bff'),
            'PostgreSQL': status('db'),
            'API p95 · 5 min': number('p95', 3, ' s'),
            tr('Активные оповещения', 'Белсенді ескертулер', 'Firing alerts'): number('alerts', 0, ''),
            tr('Доступность метрик Home за сутки', 'Home метрикаларының тәуліктік қолжетімділігі', 'Home scrape availability · 24 h'): number('day', 2, '%'),
          };
          return ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              Text(tr('Доступность источников метрик', 'Метрика көздерінің қолжетімділігі', 'Metric source availability'),
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: ZSpace.md),
              ZCard(child: Column(children: [
                for (final row in rows.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(row.key),
                    subtitle: Text(row.value),
                  ),
              ])),
              TextButton.icon(
                onPressed: () => setState(() => snapshot = load()),
                icon: const Icon(Icons.refresh),
                label: Text(tr('Обновить', 'Жаңарту', 'Refresh')),
              ),
            ],
          );
        },
      ),
    );
  }
}
