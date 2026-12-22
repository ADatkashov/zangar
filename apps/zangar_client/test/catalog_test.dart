import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/catalog/catalog_controller.dart';
import 'package:zangar_client/catalog/catalog_repository.dart';
import 'package:zangar_client/shell/catalog_tab.dart';
import 'package:zangar_client/ui/theme.dart';

class _Repository implements CatalogRepository {
  final requests =
      <
        ({
          String query,
          int page,
          String? category,
          String? city,
          String language,
        })
      >[];
  final pending = <Completer<CatalogPage>>[];
  final serviceRequests = <({String query, int page, String? category})>[];
  final servicePending = <Completer<CatalogServicePage>>[];

  @override
  Future<CatalogServicePage> servicePage({
    required String language,
    String? city,
    required String query,
    String? category,
    required int page,
  }) {
    serviceRequests.add((query: query, page: page, category: category));
    final response = Completer<CatalogServicePage>();
    servicePending.add(response);
    return response.future;
  }

  @override
  Future<CatalogPage> categoryPage({
    required String language,
    String? city,
    required String query,
    String? category,
    required int page,
  }) {
    requests.add((
      query: query,
      page: page,
      category: category,
      city: city,
      language: language,
    ));
    final response = Completer<CatalogPage>();
    pending.add(response);
    return response.future;
  }
}

const _plumbing = CatalogCategory(
  id: 'plumbing',
  title: 'Сантехника',
  description: 'Установка, замена и ремонт сантехники',
  icon: 'plumbing',
  rating: 4.9,
  reviewCount: 12,
);
const _repair = CatalogCategory(
  id: 'repair',
  title: 'Ремонт',
  description: 'Отделочные и ремонтные работы',
  icon: 'repair',
  reviewCount: 0,
);

const _faucet = CatalogService(
  id: 'faucet',
  title: 'Установка смесителя',
  description: 'Установка и подключение',
  categoryId: 'plumbing',
  priceFromTenge: 6000,
);
const _toilet = CatalogService(
  id: 'toilet',
  title: 'Установка унитаза',
  description: 'Монтаж и подключение',
  categoryId: 'plumbing',
  priceFromTenge: 15000,
);

CatalogPage _page(List<CatalogCategory> items, {bool more = false}) =>
    CatalogPage(
      city: 'almaty',
      filters: const [
        CatalogFilter('plumbing', 'Сантехника'),
        CatalogFilter('repair', 'Ремонт'),
      ],
      items: items,
      hasMore: more,
    );

Future<void> _mount(
  WidgetTester tester,
  _Repository repository, {
  Locale locale = const Locale('ru'),
  bool dark = false,
  double scale = 1,
  Size size = const Size(393, 750),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? zangarDarkTheme() : zangarLightTheme(),
      locale: locale,
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: RepaintBoundary(
        key: const Key('catalog-golden'),
        child: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: CatalogTab(
                repository: repository,
                city: 'almaty',
                onBack: () {},
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('ignores obsolete queries and retries the current next page', (
    tester,
  ) async {
    final repository = _Repository();
    final catalog = CatalogController(repository);
    addTearDown(catalog.dispose);
    catalog.configure(language: 'ru', city: 'almaty');
    repository.pending[0].complete(_page([_plumbing, _repair]));
    await tester.pump();
    expect(catalog.servicesMode, isFalse);

    catalog.search('old');
    await tester.pump(const Duration(milliseconds: 301));
    catalog.search('new');
    await tester.pump(const Duration(milliseconds: 301));
    expect(catalog.servicesMode, isTrue);
    expect(repository.serviceRequests.map((request) => request.query), [
      'old',
      'new',
    ]);

    repository.servicePending[1].complete(
      CatalogServicePage(city: 'almaty', total: 2, items: [_faucet], hasMore: true),
    );
    await tester.pump();
    repository.servicePending[0].complete(
      CatalogServicePage(city: 'almaty', total: 1, items: [_toilet], hasMore: false),
    );
    await tester.pump();
    expect(catalog.services, [_faucet]);

    catalog.loadMore();
    expect(repository.serviceRequests.last.page, 1);
    repository.servicePending[2].completeError(StateError('network'));
    await tester.pump();
    expect(catalog.services, [_faucet]);
    expect(catalog.error, isA<StateError>());
    final retry = catalog.retry();
    expect(repository.serviceRequests.last.page, 1);
    repository.servicePending[3].complete(
      CatalogServicePage(city: 'almaty', total: 2, items: [_toilet], hasMore: false),
    );
    await retry;
    expect(catalog.services, [_faucet, _toilet]);
  });

  testWidgets('a chosen category lists its services and loads the chips first when they are not known yet', (
    tester,
  ) async {
    final repository = _Repository();
    final catalog = CatalogController(repository);
    addTearDown(catalog.dispose);
    catalog.apply(category: 'plumbing');
    catalog.configure(language: 'ru', city: 'almaty');
    await tester.pump();
    expect(repository.requests.single.query, '');
    repository.pending[0].complete(_page([_plumbing, _repair]));
    await tester.pump();
    expect(repository.serviceRequests.single.category, 'plumbing');
    repository.servicePending[0].complete(
      CatalogServicePage(city: 'almaty', total: 1, items: [_faucet], hasMore: false),
    );
    await tester.pump();
    expect(catalog.services, [_faucet]);
    expect(catalog.total, 1);
    expect(catalog.filters, hasLength(2));
    catalog.select(null);
    await tester.pump();
    expect(catalog.servicesMode, isFalse);
  });

  testWidgets('renders loading, retry, empty and unrated states', (
    tester,
  ) async {
    final repository = _Repository();
    await _mount(tester, repository);
    expect(find.byKey(const Key('catalog-loading')), findsOneWidget);
    repository.pending[0].completeError(StateError('network'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('catalog-error')), findsOneWidget);
    await tester.tap(find.text('Повторить'));
    repository.pending[1].complete(_page([]));
    await tester.pumpAndSettle();
    expect(find.text('Услуги не найдены'), findsOneWidget);
    final refresh = tester.state<RefreshIndicatorState>(
      find.byType(RefreshIndicator),
    );
    final refreshing = refresh.show();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(repository.pending, hasLength(3));
    repository.pending[2].complete(_page([_plumbing, _repair]));
    await tester.pumpAndSettle();
    await refreshing;
    expect(find.text('Пока нет отзывов'), findsOneWidget);
    expect(find.text('4,9'), findsOneWidget);
  });

  testWidgets('picking a category unfocuses the search field so the keyboard stays away after a details screen closes', (
    tester,
  ) async {
    final repository = _Repository();
    await _mount(tester, repository);
    repository.pending[0].complete(_page([_plumbing, _repair]));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.hasPrimaryFocus, isTrue);
    expect(find.byType(EditableText), findsOneWidget);
    expect(tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus, isTrue);
    await tester.tap(find.text(_plumbing.title).first);
    await tester.pump();
    expect(tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus, isFalse);
  });

  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';
    testWidgets('Russian catalog golden in $theme theme', (tester) async {
      await tester.runAsync(() async {
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
        for (final name in ['Manrope', 'Inter']) {
          final bytes = File(
            '../../packages/zangar_design/fonts/$name-Variable.ttf',
          ).readAsBytesSync();
          await (FontLoader(
            'packages/zangar_design/$name',
          )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        }
      });
      final repository = _Repository();
      await _mount(tester, repository, dark: dark);
      repository.pending.single.complete(_page([_plumbing, _repair]));
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(const Key('catalog-golden')),
        matchesGoldenFile('goldens/catalog-$theme.png'),
      );
    });
  }

  for (final (locale, hint) in const [
    (Locale('ru'), 'Найти услугу'),
    (Locale('kk'), 'Қызметті іздеу'),
    (Locale('en'), 'Find a service'),
  ]) {
    testWidgets('${locale.languageCode} supports a narrow screen at 200%', (
      tester,
    ) async {
      final repository = _Repository();
      await _mount(
        tester,
        repository,
        locale: locale,
        size: const Size(320, 620),
        dark: true,
        scale: 2,
      );
      expect(repository.requests.single.language, locale.languageCode);
      expect(repository.requests.single.city, 'almaty');
      repository.pending.single.complete(_page([_plumbing, _repair]));
      await tester.pumpAndSettle();
      expect(find.text(hint), findsOneWidget);
      expect(find.text(_plumbing.title), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
