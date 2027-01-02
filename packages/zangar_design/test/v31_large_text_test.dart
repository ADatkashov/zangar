import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

const _title = 'Замена смесителя и электроприборов';
const _value = 'от 125 000 – 180 000 ₸';
const _long = 'Мастер подтвердит время после осмотра, обычно в течение часа';

void _none() {}
void _set(Object? _) {}
const _tap = _none;

/// Every shared V3.1 widget with long Russian content, one entry per widget so a failure names it.
final Map<String, Widget Function()> _widgets = {
  'button': () => ZV31Button(label: _title, icon: ZV31Glyph.phone, onPressed: _tap),
  'actionBar': () => const ZV31ActionBar(
    primary: ZV31Button(label: 'Подтвердить выполнение', onPressed: _tap),
    secondary: ZV31Button(label: 'Сообщить о проблеме', style: ZV31ButtonStyle.secondary, onPressed: _tap),
  ),
  'statusTag': () => const ZV31StatusTag('Ожидает подтверждения клиента', tone: ZV31Tone.warning),
  'search': () => const ZV31Search(hint: _long, clearLabel: 'Очистить', onFilter: _tap, filterLabel: 'Фильтр'),
  'segmented': () =>
      const ZV31Segmented(segments: {0: 'Активные', 1: 'Завершённые', 2: 'Отменённые'}, selected: 0, onSelected: _set),
  'serviceCard': () => const ZV31ServiceCard(title: _title, price: _value, rating: '4,9 · 128', onTap: _tap),
  'orderCard': () => ZV31OrderCard(
    title: _title,
    price: _value,
    time: 'Сегодня, 14:00–16:00',
    meta: _long,
    status: const ZV31StatusTag('Принят в работу'),
    actions: const [
      ZV31Button(label: 'Позвонить', medium: true, onPressed: _tap),
      ZV31Button(label: 'Написать', medium: true, style: ZV31ButtonStyle.secondary, onPressed: _tap),
    ],
  ),
  'priceBar': () => const ZV31PriceBar(title: _value, meta: _long, action: 'Продолжить', onPressed: _tap),
  'chatBubble': () => const ZV31ChatBubble(text: _long, meta: '14:02 · доставлено', own: true),
  'chip': () => const ZV31Chip(label: _title, count: 12, selected: true, onTap: _tap),
  'filterChip': () => const ZV31FilterChip(label: 'Категория', value: _title, onTap: _tap, onClear: _tap),
  'choiceRow': () => const ZV31ChoiceRow(title: _title, subtitle: _long, selected: true, onTap: _tap),
  'masterRow': () => const ZV31MasterRow(name: _title, initials: 'ЕС', meta: _long, busyNote: _long, onTap: _tap),
  'dayChip': () => const ZV31DayChip(weekday: 'Пн', day: '28', selected: true, onTap: _tap),
  'timeSlot': () => const ZV31TimeSlot(time: '14:00–16:00', onTap: _tap),
  'navBar': () => const ZV31NavBar(
    items: [
      ZV31NavItem(ZV31Glyph.grid, 'Главная'),
      ZV31NavItem(ZV31Glyph.bag, 'Заказы'),
      ZV31NavItem(ZV31Glyph.chat, 'Сообщения'),
      ZV31NavItem(ZV31Glyph.settings, 'Настройки'),
    ],
    index: 0,
    onSelected: _set,
  ),
  'listRow': () =>
      const ZV31ListRow(title: _title, subtitle: _long, trailing: _value, icon: ZV31Glyph.money, onTap: _tap),
  'input': () => const ZV31Input(label: _title, hint: _long, errorText: _long, icon: ZV31Glyph.phone),
  'toggleRow': () => const ZV31ToggleRow(title: _title, subtitle: _long, value: true, onChanged: _set),
  'sectionHeader': () => const ZV31SectionHeader(title: _title, action: 'Показать все', onAction: _tap),
  'summaryLine': () => const ZV31SummaryLine(label: _title, value: _value, total: true),
  'banner': () => const ZV31Banner(text: _long, title: _title, tone: ZV31Tone.danger),
  'timelineItem': () => const ZV31TimelineItem(title: _title, state: ZV31StepState.current, time: '16:40'),
  'kpi': () => const ZV31Kpi(label: _title, value: _value, note: _long, onTap: _tap),
  'rating': () => const ZV31Rating(value: '4,9', count: '1 280'),
  'ratingInput': () => ZV31RatingInput(value: 3, onChanged: _set, labelFor: (v) => '$v'),
  'slideAction': () => const ZV31SlideAction(
    label: 'Проведите: я на месте',
    tapLabel: 'Подтвердить прибытие',
    cancelLabel: 'Отмена',
    onConfirmed: _tap,
  ),
  'stageBar': () => const ZV31StageBar(stage: 3, caption: _long),
  'skeleton': () => const ZV31Skeleton(label: 'Загрузка'),
  'dialog': () => const ZV31Dialog(
    title: _title,
    body: _long,
    action: 'Отменить заказ',
    back: 'Назад',
    onAction: _tap,
    onBack: _tap,
  ),
  'sheetHeader': () => const ZV31SheetHeader(title: _title, subtitle: _long, closeLabel: 'Закрыть', onClose: _tap),
  'sidePanel': () =>
      const ZV31SidePanel(title: _title, subtitle: _long, closeLabel: 'Закрыть', onClose: _tap, child: Text(_long)),
};

void main() {
  for (final brightness in Brightness.values) {
    for (final family in ZV31Family.values) {
      for (final entry in _widgets.entries) {
        testWidgets('${entry.key} · 320 dp · text 2.0 · ${family.name} ${brightness.name}', (tester) async {
          tester.view.physicalSize = const Size(320, 1400);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final widget = entry.value();
          await tester.pumpWidget(
            MaterialApp(
              theme: zangarV31Theme(family, brightness),
              builder: (context, app) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
                child: app!,
              ),
              home: Scaffold(
                body: entry.key == 'sidePanel' || entry.key == 'dialog'
                    ? widget
                    : SingleChildScrollView(padding: const EdgeInsets.all(20), child: widget),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull);
          if (entry.key != 'skeleton') await expectLater(tester, meetsGuideline(textContrastGuideline));
        });
      }
    }
  }
}
