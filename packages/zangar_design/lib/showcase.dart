/// Internal component catalog for developers. Not exported from `zangar_design.dart`, so apps do not ship it.
/// Run it from `example/`. All content is fictional demo data.
library;

import 'package:material_ui/material_ui.dart';

import 'zangar_design.dart';

enum ShowcaseApp { client, business, pro, control }

/// Reference viewports of the readiness matrix. `null` means "use the window".
const showcaseViewports = <String, Size?>{
  'window': null,
  '320×568': Size(320, 568),
  '360×800': Size(360, 800),
  '390×844': Size(390, 844),
  '412×915': Size(412, 915),
  '834×1112': Size(834, 1112),
  '1112×834': Size(1112, 834),
  '1440×900': Size(1440, 900),
  '1920×1080': Size(1920, 1080),
};

const showcaseLanguages = ['ru', 'kk', 'en'];
const showcaseTextScales = [1.0, 1.5, 2.0];

/// Theme of one app, built from the tokens. Pro and Business apply their token overlays on the shared theme; the apps
/// add their own component themes on top, so this is the token layer and not a pixel copy of an app.
ThemeData showcaseTheme(ShowcaseApp app, {required bool dark, bool bundledFonts = true}) {
  final base = dark ? zangarDarkTheme(bundledFonts: bundledFonts) : zangarLightTheme(bundledFonts: bundledFonts);
  final overlay = switch ((app, dark)) {
    (ShowcaseApp.pro, false) => (ZTokenProLight.primary, ZTokenProLight.onPrimary, ZTokenProLight.primaryContainer,
        ZTokenProLight.onPrimaryContainer, ZTokenProLight.background),
    (ShowcaseApp.pro, true) => (ZTokenProDark.primary, ZTokenProDark.onPrimary, ZTokenProDark.primaryContainer,
        ZTokenProDark.onPrimaryContainer, ZTokenProDark.background),
    (ShowcaseApp.business, false) => (ZTokenBusinessLight.primary, ZTokenBusinessLight.onPrimary,
        ZTokenBusinessLight.primaryContainer, ZTokenBusinessLight.onPrimaryContainer, ZTokenBusinessLight.background),
    (ShowcaseApp.business, true) => (ZTokenBusinessDark.primary, ZTokenBusinessDark.onPrimary,
        ZTokenBusinessDark.primaryContainer, ZTokenBusinessDark.onPrimaryContainer, ZTokenBusinessDark.background),
    _ => null,
  };
  if (overlay == null) return base;
  final (primary, onPrimary, container, onContainer, background) = overlay;
  final colors = base.extension<ZangarColors>()!;
  return base.copyWith(
    colorScheme: base.colorScheme.copyWith(
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: container,
      onPrimaryContainer: onContainer,
    ),
    scaffoldBackgroundColor: background,
    extensions: [
      ZangarColors(
        background: background,
        card: colors.card,
        ink: colors.ink,
        muted: colors.muted,
        outline: colors.outline,
        skeleton: colors.skeleton,
        primary: primary,
        onPrimary: onPrimary,
        primaryContainer: container,
        onPrimaryContainer: onContainer,
        danger: colors.danger,
        onDanger: colors.onDanger,
        pending: colors.pending,
        confirmed: colors.confirmed,
        success: colors.success,
        neutral: colors.neutral,
      ),
    ],
  );
}

const _text = <String, List<String>>{
  // key: [ru, kk, en]
  'actions': ['Действия', 'Әрекеттер', 'Actions'],
  'inputs': ['Ввод', 'Енгізу', 'Inputs'],
  'status': ['Статусы и карточки', 'Мәртебелер мен карточкалар', 'Status and cards'],
  'states': ['Состояния системы', 'Жүйе күйлері', 'System states'],
  'tokens': ['Цвета', 'Түстер', 'Colours'],
  'primary': ['Отправить заявку', 'Өтінім жіберу', 'Send request'],
  'secondary': ['Изменить адрес', 'Мекенжайды өзгерту', 'Change address'],
  'textAction': ['Подробнее', 'Толығырақ', 'Details'],
  'disabled': ['Недоступно', 'Қолжетімсіз', 'Unavailable'],
  'search': ['Какая услуга нужна?', 'Қандай қызмет керек?', 'What service do you need?'],
  'comment': ['Комментарий к заказу', 'Тапсырысқа түсініктеме', 'Order comment'],
  'fieldError': ['Заполните поле', 'Өрісті толтырыңыз', 'Fill in this field'],
  'urgent': ['Срочный вызов', 'Шұғыл шақыру', 'Urgent visit'],
  'service': ['Замена смесителя на кухне', 'Ас үйдегі араластырғышты ауыстыру', 'Kitchen mixer tap replacement'],
  'price': ['от 4 000 ₸', '4 000 ₸ бастап', 'from 4 000 ₸'],
  'pending': ['Ожидает подтверждения', 'Растауды күтуде', 'Awaiting confirmation'],
  'confirmed': ['Подтверждена', 'Расталды', 'Confirmed'],
  'success': ['Выполнен', 'Орындалды', 'Completed'],
  'neutral': ['Отменён', 'Бас тартылды', 'Cancelled'],
  'declined': ['Отклонён', 'Қабылданбады', 'Declined'],
  'danger': ['Спор открыт', 'Дау ашылды', 'Dispute open'],
  'loading': ['Загрузка заказов', 'Тапсырыстар жүктелуде', 'Loading orders'],
  'empty': ['Заказов пока нет', 'Әзірге тапсырыс жоқ', 'No orders yet'],
  'error': ['Не удалось загрузить', 'Жүктеу мүмкін болмады', 'Could not load'],
  'offline': ['Нет соединения', 'Байланыс жоқ', 'No connection'],
  'denied': ['Нет доступа к разделу', 'Бөлімге рұқсат жоқ', 'No access to this section'],
  'expired': ['Сессия завершена', 'Сессия аяқталды', 'Session expired'],
  'retry': ['Повторить', 'Қайталау', 'Retry'],
  'signIn': ['Войти снова', 'Қайта кіру', 'Sign in again'],
};

String _tr(String key, String language) => _text[key]![showcaseLanguages.indexOf(language)];

/// The catalog content for one language; theme, size and text scale come from the surrounding context.
class ShowcaseGallery extends StatelessWidget {
  const ShowcaseGallery({super.key, required this.language});
  final String language;

  @override
  Widget build(BuildContext context) {
    String t(String key) => _tr(key, language);
    final theme = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);

    Widget section(String key, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(t(key), style: theme.titleLarge)),
          for (final child in children) ...[const SizedBox(height: ZSpace.sm), child],
        ],
      ),
    );

    Widget state(Widget child) => SizedBox(height: 280, child: ZCard(child: child));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(ZSpace.md),
      child: ZContentWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            section('actions', [
              FilledButton(onPressed: () {}, child: Text(t('primary'))),
              OutlinedButton(onPressed: () {}, child: Text(t('secondary'))),
              TextButton(onPressed: () {}, child: Text(t('textAction'))),
              FilledButton(onPressed: null, child: Text(t('disabled'))),
            ]),
            section('inputs', [
              TextField(decoration: InputDecoration(hintText: t('search'))),
              TextField(decoration: InputDecoration(labelText: t('comment'), errorText: t('fieldError'))),
              ZSwitchRow(
                icon: Icons.bolt_outlined,
                title: t('urgent'),
                subtitle: t('textAction'),
                value: true,
                onChanged: (_) {},
              ),
            ]),
            section('status', [
              ZCard(
                onTap: () {},
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('service'), style: theme.titleMedium),
                    Text(t('price'), style: theme.bodyMedium),
                  ],
                ),
              ),
              Wrap(
                spacing: ZSpace.sm,
                runSpacing: ZSpace.sm,
                children: [
                  for (final kind in ZStatusKind.values) ZStatusBadge(kind: kind, label: t(kind.name)),
                ],
              ),
              const Align(alignment: Alignment.centerLeft, child: ZShimmer(child: ZSkeleton(width: 160))),
            ]),
            section('states', [
              state(ZLoadingState(label: t('loading'))),
              state(ZEmptyState(title: t('empty'))),
              state(ZErrorState(title: t('error'), retryLabel: t('retry'), onRetry: () {})),
              state(ZOfflineState(title: t('offline'), retryLabel: t('retry'), onRetry: () {})),
              state(ZPermissionDeniedState(title: t('denied'))),
              state(ZSessionExpiredState(title: t('expired'), signInLabel: t('signIn'), onSignIn: () {})),
            ]),
            section('tokens', [
              Wrap(
                spacing: ZSpace.sm,
                runSpacing: ZSpace.sm,
                children: [
                  for (final (name, color) in [
                    ('background', z.background),
                    ('card', z.card),
                    ('ink', z.ink),
                    ('muted', z.muted),
                    ('outline', z.outline),
                    ('primary', z.primary),
                    ('primaryContainer', z.primaryContainer),
                    ('danger', z.danger),
                  ])
                    Column(
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(color: color, border: Border.all(color: z.outline)),
                          child: const SizedBox.square(dimension: ZSpace.minTarget),
                        ),
                        Text(name, style: theme.bodySmall),
                      ],
                    ),
                ],
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

/// The interactive shell: pick app, theme, language, viewport and text scale.
class ZShowcase extends StatefulWidget {
  const ZShowcase({super.key});
  @override
  State<ZShowcase> createState() => _ShowcaseState();
}

class _ShowcaseState extends State<ZShowcase> {
  var _app = ShowcaseApp.client;
  var _dark = false;
  var _language = showcaseLanguages.first;
  var _viewport = showcaseViewports.keys.first;
  var _scale = showcaseTextScales.first;

  Widget _choice<T>(T value, Iterable<T> values, String Function(T) label, ValueChanged<T> onChanged) =>
      DropdownButton<T>(
        value: value,
        items: [for (final v in values) DropdownMenuItem(value: v, child: Text(label(v)))],
        onChanged: (v) => setState(() => onChanged(v as T)),
      );

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ZANGAR components',
    theme: showcaseTheme(_app, dark: _dark),
    home: Builder(
      builder: (context) => Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Wrap(
                spacing: ZSpace.md,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _choice(_app, ShowcaseApp.values, (a) => a.name, (a) => _app = a),
                  _choice(_dark, const [false, true], (d) => d ? 'dark' : 'light', (d) => _dark = d),
                  _choice(_language, showcaseLanguages, (l) => l.toUpperCase(), (l) => _language = l),
                  _choice(_viewport, showcaseViewports.keys, (v) => v, (v) => _viewport = v),
                  _choice(_scale, showcaseTextScales, (s) => '${(s * 100).round()}%', (s) => _scale = s),
                ],
              ),
              Expanded(child: _preview(context)),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _preview(BuildContext context) {
    final size = showcaseViewports[_viewport];
    final media = MediaQuery.of(context);
    final gallery = MediaQuery(
      data: media.copyWith(size: size ?? media.size, textScaler: TextScaler.linear(_scale)),
      child: Material(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: ShowcaseGallery(language: _language),
      ),
    );
    if (size == null) return gallery;
    return Padding(
      padding: const EdgeInsets.all(ZSpace.sm),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border.all(color: ZangarColors.of(context).outline)),
          child: SizedBox.fromSize(size: size, child: gallery),
        ),
      ),
    );
  }
}
