import 'package:zangar_client/catalog/catalog_repository.dart';
import 'dart:async';

import 'package:zangar_client/shell/notification_center.dart';
import 'package:zangar_client/shell/support_center.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/booking/http_backend.dart' show BookingApiException;
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/booking/repository.dart';
import 'package:zangar_client/home/home_api.dart';
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/service_details/details_api.dart';
import 'package:zangar_client/service_details/details_models.dart';
import 'package:zangar_client/ui/strings_booking.dart' show formatPrice;

import 'support.dart';

/// Test double for the (not yet existing) booking contract. It lives in tests only and is never wired into the app.
class FakeBackend implements ServiceCatalog, BookingApi, HomeApi, ServiceDetailsApi, CatalogRepository {
  FakeBackend({this.services = const [], this.listError, this.slotError, this.categories = const []});

  // ---- Home (test data only) ----
  HomeData? homeData;
  Object? homeError;
  final favorites = <String>{};
  Object? favoriteError;
  int unread = 0;
  int homeLoads = 0;
  String? homeLang;

  // ---- Service details (test data only) ----
  ServiceDetails? detailsOverride;
  Object? detailsError;
  int detailsLoads = 0;
  String? detailsLang;
  String? detailsCity;

  @override
  Future<ServiceDetails> details(String id, {String? city, required String lang}) async {
    detailsLoads++;
    detailsLang = lang;
    detailsCity = city;
    if (detailsError != null) throw detailsError!;
    if (detailsOverride != null) return detailsOverride!;
    final o = services.where((x) => x.id == id).firstOrNull;
    if (o == null) throw const BookingApiException(404, 'service_not_found');
    return ServiceDetails(
      id: o.id,
      title: o.title,
      description: o.summary,
      citySlug: 'almaty',
      gallery: const [],
      rating: o.rating,
      reviewCount: o.reviews ?? 0,
      price: ServicePrice(type: PriceType.from, amount: o.priceFromTenge, currency: 'KZT'),
      benefits: const [ServiceBenefit(BenefitType.flexibleTime)],
      included: [for (var i = 0; i < o.included.length; i++) IncludedWork(id: '$i', title: o.included[i])],
      favorite: favorites.contains(o.id),
      orderAvailable: true,
    );
  }

  @override
  Future<CatalogPage> categoryPage({
    required String language,
    String? city,
    required String query,
    String? category,
    required int page,
  }) async {
    final plumbing = switch (language) {
      'en' => 'Plumbing',
      _ => 'Сантехника',
    };
    final electrical = switch (language) {
      'en' => 'Electrical',
      _ => 'Электрика',
    };
    final rows = [
      CatalogCategory(id: 'k1', title: plumbing, description: 'Test plumbing', reviewCount: 0),
      CatalogCategory(id: 'k2', title: electrical, description: 'Test electrical', rating: 4.8, reviewCount: 2),
    ];
    return CatalogPage(
      city: city ?? 'almaty',
      filters: [for (final row in rows) CatalogFilter(row.id, row.title)],
      items: [
        for (final row in rows)
          if ((category == null || category == row.id) &&
              '${row.title} ${row.description}'.toLowerCase().contains(query.toLowerCase()))
            row,
      ],
      hasMore: false,
    );
  }

  /// Concrete services of the catalog. Offers without a category (most test offers) appear under every category.
  @override
  Future<CatalogServicePage> servicePage({
    required String language,
    String? city,
    required String query,
    String? category,
    required int page,
  }) async {
    if (listError != null) throw listError!;
    final all = listGate != null ? await listGate!.future : services;
    final rows = [
      for (final o in all)
        if ((category == null || o.categoryId == null || o.categoryId == category) &&
            '${o.title} ${o.summary}'.toLowerCase().contains(query.toLowerCase()))
          CatalogService(
            id: o.id,
            title: o.title,
            description: o.summary,
            categoryId: o.categoryId,
            priceFromTenge: o.priceFromTenge,
            priceType: o.priceType,
            rating: o.rating,
            reviewCount: o.reviews ?? 0,
            favorite: favorites.contains(o.id),
          ),
    ];
    return CatalogServicePage(city: city ?? 'almaty', total: rows.length, items: rows, hasMore: false);
  }

  @override
  Future<HomeData> home(String lang) async {
    homeLoads++;
    homeLang = lang;
    if (homeError != null) throw homeError!;
    return homeData ??
        HomeData(
          city: const HomeCity(slug: 'almaty', name: 'Алматы'),
          unread: unread,
          banners: const [
            HomeBanner(id: 'b1', title: 'Домашние услуги для вашего дома', subtitle: 'Проверенные мастера, гарантия и безопасная оплата', cta: 'Заказать услугу', action: BannerAction(type: 'catalog')),
          ],
          categories: const [HomeCategory(id: 'k1', title: 'Сантехника', icon: 'plumbing'), HomeCategory(id: 'k2', title: 'Электрика', icon: 'electrical')],
          popular: [for (final o in services) PopularService(id: o.id, title: o.title, priceFromTenge: o.priceFromTenge, favorite: favorites.contains(o.id))],
        );
  }

  @override
  Future<void> setFavorite(String serviceId, bool favorite) async {
    if (favoriteError != null) throw favoriteError!;
    favorite ? favorites.add(serviceId) : favorites.remove(serviceId);
  }

  @override
  Future<ServiceOffer> service(String id) async => services.firstWhere((o) => o.id == id);

  List<OfferCategory> categories;

  List<ServiceOffer> services;
  Object? listError;
  Object? slotError;
  Completer<List<ServiceOffer>>? listGate;
  Set<String> busy = {'11:00', '12:00'};
  Object? submitError;
  Completer<BookingRequest>? submitGate;
  int submits = 0;
  BookingStatus serverStatus = BookingStatus.pending;
  bool refreshFails = false;
  BookingRequest? last;
  List<BookingRequest>? orders;

  @override
  Future<List<ServiceOffer>> listServices() {
    if (listGate != null) return listGate!.future;
    if (listError != null) return Future.error(listError!);
    return Future.value(services);
  }

  @override
  Future<List<OfferCategory>> listCategories() async => categories;

  @override
  Future<List<TimeSlot>> slots(String serviceId, DateTime day) async {
    if (slotError != null) throw slotError!;
    return [
      for (final h in [9, 10, 11, 12, 14, 15])
        TimeSlot(DateTime(day.year, day.month, day.day, h), available: !busy.contains('${h.toString().padLeft(2, '0')}:00')),
    ];
  }

  @override
  Future<BookingRequest> submit(BookingDraft d) async {
    submits++;
    if (submitGate != null) return submitGate!.future;
    if (submitError != null) throw submitError!;
    return last = BookingRequest(id: 'r1', draft: d, status: BookingStatus.pending);
  }

  @override
  Future<BookingRequest> refresh(String id) async {
    if (refreshFails) throw StateError('offline');
    return BookingRequest(id: id, draft: last!.draft, status: serverStatus);
  }

  @override
  Future<List<BookingRequest>> mine() async => orders ?? (last == null ? [] : [last!]);

  List<PriceProposal> priceList = [];
  Object? decideError;
  final decisions = <String>[];

  @override
  Future<List<PriceProposal>> prices(String id) async => List.of(priceList);

  @override
  Future<PriceProposal> decidePrice(String id, String priceId, {required bool approve}) async {
    decisions.add('${approve ? 'approve' : 'reject'}:$priceId');
    if (decideError != null) throw decideError!;
    final i = priceList.indexWhere((p) => p.id == priceId);
    final o = priceList[i];
    return priceList[i] = PriceProposal(id: o.id, kind: o.kind, title: o.title, amountTenge: o.amountTenge, status: approve ? PriceStatus.approved : PriceStatus.rejected);
  }

  OrderReview? reviewOnServer;
  List<Dispute> disputeList = [];
  Object? reviewError;
  Object? disputeError;
  final submittedReviews = <String>[];
  final openedDisputes = <String>[];

  Object? feedbackLoadError;
  bool confirmedOnServer = false;
  Object? confirmError;
  final confirmCalls = <String>[];

  @override
  Future<bool> completionConfirmed(String id) async => confirmedOnServer;

  @override
  Future<void> confirmCompletion(String id) async {
    confirmCalls.add(id);
    if (confirmError != null) throw confirmError!;
    confirmedOnServer = true;
  }

  @override
  Future<OrderReview?> review(String id) async {
    if (feedbackLoadError != null) throw feedbackLoadError!;
    return reviewOnServer;
  }

  @override
  Future<OrderReview> submitReview(String id, {required int rating, String? comment}) async {
    submittedReviews.add('$rating:${comment ?? ''}');
    if (reviewError != null) throw reviewError!;
    return reviewOnServer = OrderReview(rating: rating, comment: comment == null || comment.trim().isEmpty ? null : comment.trim());
  }

  List<BookingPhoto> photoList = const [];
  final viewedPhotos = <String>[];

  @override
  Future<List<BookingPhoto>> photos(String id) async => photoList;

  @override
  Future<String> photoViewUrl(String id, String photoId) async {
    viewedPhotos.add(photoId);
    throw const BookingApiException(503, 'storage_not_configured', null);
  }

  @override
  Future<List<Dispute>> disputes(String id) async => List.of(disputeList);

  @override
  Future<Dispute> openDispute(String id, {required DisputeReason reason, required String description}) async {
    openedDisputes.add('${reason.name}:$description');
    if (disputeError != null) throw disputeError!;
    final d = Dispute(id: 'd${disputeList.length + 1}', reason: reason, description: description.trim(), status: DisputeStatus.open);
    disputeList.add(d);
    return d;
  }
}

const electrician = ServiceOffer(
  id: 'el',
  title: 'Электрик',
  summary: 'Розетки, люстры, проводка',
  priceFromTenge: 8000,
  masterName: 'Ерлан Сейтов',
  rating: 4.9,
  reviews: 128,
  included: ['Замена розеток', 'Установка светильников'],
  hours: 'Пн–Сб 09:00–20:00',
);

final fixedNow = DateTime(2026, 12, 3, 8);

Future<Harness> signedIn(WidgetTester t, FakeBackend? b,
    {Size size = const Size(400, 800), double textScale = 1, Widget Function(Widget)? wrap, Future<void> Function()? beforeSignIn, bool openServices = true, NotificationCenter? notifications, SupportCenter? support}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final h = Harness();
  final app = b == null
      ? ZangarApp(controller: h.controller, now: () => fixedNow, notifications: notifications, support: support)
      : ZangarApp(controller: h.controller, catalog: b, api: b, now: () => fixedNow, notifications: notifications, support: support);
  await t.pumpWidget(wrap == null ? app : wrap(app));
  await h.controller.bootstrap();
  await t.pumpAndSettle();
  await beforeSignIn?.call();
  await nativeSignIn(t);
  if (openServices) await openHomeServices(t);
  return h;
}

/// ZANGAR home -> the one catalog with a category chosen, so that the concrete services are listed.
Future<void> openHomeServices(WidgetTester t) async {
  await t.tap(find.byKey(const Key('category-tile-k1')));
  await pause(t);
}

Future<void> pause(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('real wiring: no booking API -> honest "not connected" state, no invented services', (t) async {
    await signedIn(t, null, openServices: false);
    expect(find.byKey(const Key('home-error')), findsOneWidget);
    expect(find.text('Сервис пока не подключён'), findsOneWidget);
    expect(find.byKey(const Key('banner-cta')), findsNothing); // no invented banners, categories or prices
    await t.tap(find.byKey(const Key('tab-catalog')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('catalog-error')), findsOneWidget);
    expect(find.text('Не удалось загрузить услуги'), findsOneWidget);
    expect(find.text('Электрик'), findsNothing);
  });

  testWidgets('loading shows skeleton rows, then the list', (t) async {
    final b = FakeBackend(services: [electrician])..listGate = Completer();
    await signedIn(t, b);
    expect(find.byKey(const Key('catalog-loading')), findsOneWidget);
    b.listGate!.complete([electrician]);
    await pause(t);
    expect(find.byKey(const Key('catalog-loading')), findsNothing);
    expect(find.text('Электрик'), findsOneWidget);
  });

  testWidgets('category chips switch the services of the catalog', (t) async {
    const plumber = ServiceOffer(id: 's2', title: 'Сантехник', summary: 'Трубы', priceFromTenge: 6000, masterName: 'Нурлан', categoryId: 'k1');
    final tagged = ServiceOffer(id: electrician.id, title: electrician.title, summary: electrician.summary, priceFromTenge: electrician.priceFromTenge, masterName: electrician.masterName, categoryId: 'k2');
    final b = FakeBackend(services: [tagged, plumber]);
    await signedIn(t, b);
    await pause(t);
    expect(find.text('Сантехник'), findsOneWidget);
    expect(find.text('Электрик'), findsNothing);
    await t.tap(find.byKey(const Key('catalog-filter-k2')));
    await pause(t);
    expect(find.text('Электрик'), findsOneWidget);
    expect(find.text('Сантехник'), findsNothing);
    await t.tap(find.byKey(const Key('catalog-filter-all')));
    await pause(t);
    expect(find.byKey(const Key('catalog-category-k1')), findsOneWidget);
    expect(find.text('Электрик'), findsNothing);
  });

  testWidgets('empty list and error with retry', (t) async {
    final b = FakeBackend(services: []);
    await signedIn(t, b);
    expect(find.byKey(const Key('catalog-empty')), findsOneWidget);

    b.listError = StateError('offline');
    await t.tap(find.byKey(const Key('catalog-filter-k2')));
    await pause(t);
    expect(find.byKey(const Key('catalog-error')), findsOneWidget);

    b.listError = null;
    b.services = [electrician];
    await t.tap(find.text('Повторить'));
    await pause(t);
    expect(find.text('Электрик'), findsOneWidget);
  });

  testWidgets('full booking: service -> busy slot cannot be chosen -> address required -> review -> pending, never confirmed locally', (t) async {
    final b = FakeBackend(services: [electrician]);
    await signedIn(t, b);

    await t.tap(find.byKey(const Key('service-el')));
    await pause(t);
    expect(find.byKey(const Key('details-title')), findsOneWidget);
    expect(find.textContaining('8'), findsWidgets);
    await t.tap(find.byKey(const Key('order-button')));
    await pause(t);

    // unavailable slots are visible, marked "Занято", and not selectable
    expect(find.text('Занято'), findsNWidgets(2));
    expect(tester(t, const Key('check-request')).onPressed, isNull);
    await t.tap(find.byKey(const Key('slot-11:00')));
    await t.pump();
    expect(tester(t, const Key('check-request')).onPressed, isNull);

    await t.tap(find.byKey(const Key('slot-14:00')));
    await t.pump();
    expect(tester(t, const Key('check-request')).onPressed, isNotNull);

    // street is required
    await t.tap(find.byKey(const Key('check-request')));
    await t.pump();
    expect(find.text('Укажите улицу и дом'), findsOneWidget);

    await t.enterText(find.byKey(const Key('street')), 'ул. Достык 89');
    await t.enterText(find.byKey(const Key('apartment')), '12');
    await t.enterText(find.byKey(const Key('note')), 'Не работает розетка');
    await t.tap(find.byKey(const Key('check-request')));
    await pause(t);

    expect(find.text('Проверьте заявку'), findsOneWidget);
    expect(find.text('ул. Достык 89, кв. 12, Алматы'), findsOneWidget);
    expect(find.text('14:00'), findsOneWidget);
    expect(find.text('Мастер должен подтвердить заявку. Оплата не требуется.'), findsOneWidget);
    expect(b.submits, 0);

    await t.tap(find.byKey(const Key('send')));
    await pause(t);
    expect(b.submits, 1);
    expect(find.byKey(const Key('status-title')), findsOneWidget);
    expect(find.text('Заявка отправлена'), findsOneWidget);
    expect(find.text('Ожидает подтверждения'), findsWidgets);
    expect(find.text('Подтверждена'), findsOneWidget); // only the greyed upcoming step, not a status chip
    expect(find.text('Заявка подтверждена'), findsNothing);

    // the server (partner) confirms -> only then the client shows it
    b.serverStatus = BookingStatus.confirmed;
    await t.tap(find.byKey(const Key('check-status')));
    await pause(t);
    expect(find.text('Заявка подтверждена'), findsOneWidget);
    expect(find.textContaining('Ерлан Сейтов подтвердил визит'), findsOneWidget);

    // refresh failure keeps the last known status
    b.refreshFails = true;
    await t.tap(find.byKey(const Key('check-status')));
    await pause(t);
    expect(find.byKey(const Key('status-refresh-failed')), findsOneWidget);
    expect(find.text('Заявка подтверждена'), findsOneWidget);

    // declined by the partner
    b
      ..refreshFails = false
      ..serverStatus = BookingStatus.declined;
    await t.tap(find.byKey(const Key('check-status')));
    await pause(t);
    expect(find.text('Мастер не смог принять заявку'), findsOneWidget);
  });

  testWidgets('submit: double tap sends once; slot taken and network failure show messages and allow retry', (t) async {
    final b = FakeBackend(services: [electrician]);
    await signedIn(t, b);
    await t.tap(find.byKey(const Key('service-el')));
    await pause(t);
    await t.tap(find.byKey(const Key('order-button')));
    await pause(t);
    await t.tap(find.byKey(const Key('slot-15:00')));
    await t.enterText(find.byKey(const Key('street')), 'ул. Абая 1');
    await t.pump();
    await t.tap(find.byKey(const Key('check-request')));
    await pause(t);

    b.submitGate = Completer();
    await t.tap(find.byKey(const Key('send')));
    await t.pump();
    await t.tap(find.byKey(const Key('send')), warnIfMissed: false);
    await t.pump();
    expect(b.submits, 1);
    b.submitGate!.completeError(const SlotTaken());
    await pause(t);
    expect(find.text('Это время только что заняли. Выберите другое.'), findsOneWidget);

    b
      ..submitGate = null
      ..submitError = StateError('offline');
    await t.tap(find.byKey(const Key('send')));
    await pause(t);
    expect(find.byKey(const Key('send-error')), findsOneWidget);
    expect(b.submits, 2);

    b.submitError = null;
    await t.tap(find.byKey(const Key('send')));
    await pause(t);
    expect(find.text('Заявка отправлена'), findsOneWidget);
    expect(b.submits, 3);
  });

  testWidgets('slots error and requests tab states', (t) async {
    final b = FakeBackend(services: [electrician])..slotError = StateError('offline');
    await signedIn(t, b);
    await t.tap(find.byKey(const Key('service-el')));
    await pause(t);
    await t.tap(find.byKey(const Key('order-button')));
    await pause(t);
    expect(find.byKey(const Key('slots-error')), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await pause(t);
    await t.tap(find.byKey(const Key('details-back')));
    await pause(t);
    await t.tap(find.byKey(const Key('catalog-back'))); // catalog -> ZANGAR home
    await pause(t);
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    expect(find.text('Заявок пока нет'), findsOneWidget);
  });

  testWidgets('dark mode: system dark brightness uses the dark design tokens and the flow does not overflow', (t) async {
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    final b = FakeBackend(services: [electrician]);
    await signedIn(t, b);
    final scaffold = t.widget<Scaffold>(find.byType(Scaffold).first);
    // The first Scaffold is the signed-in shell, which paints the dark Home page colour.
    expect(scaffold.backgroundColor ?? Theme.of(t.element(find.byType(Scaffold).first)).scaffoldBackgroundColor, const Color(0xFF0D0C17));
    expect(Theme.of(t.element(find.byType(Scaffold).first)).brightness, Brightness.dark);
    await t.ensureVisible(find.byKey(const Key('service-el')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('service-el')));
    await pause(t);
    expect(t.takeException(), isNull);
  });

  testWidgets('compact screen with 200% text: schedule and review do not overflow', (t) async {
    final b = FakeBackend(services: [electrician]);
    await signedIn(t, b, size: const Size(320, 568), textScale: 2.0);
    await t.ensureVisible(find.byKey(const Key('service-el')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('service-el')));
    await pause(t);
    await t.tap(find.byKey(const Key('order-button')));
    await pause(t);
    expect(t.takeException(), isNull);
    for (final k in ['slot-14:00']) {
      await t.ensureVisible(find.byKey(Key(k)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(k)));
    }
    await t.ensureVisible(find.byKey(const Key('street')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('street')), 'ул. Достык 89');
    await t.pump();
    await t.tap(find.byKey(const Key('check-request')));
    await pause(t);
    expect(t.takeException(), isNull);
  });

  /// Scrolls the status list so the price card is above the bottom bar.
  Future<void> showPrice(WidgetTester t) async {
    await t.drag(find.byType(ListView).first, const Offset(0, -400));
    await t.pumpAndSettle();
  }

  Future<FakeBackend> arrivedWithPrice(WidgetTester t, {Size size = const Size(400, 800), double textScale = 1, BookingStatus status = BookingStatus.arrived, bool withPrice = true, void Function(FakeBackend)? setup}) async {
    final b = FakeBackend(services: [electrician]);
    setup?.call(b);
    await signedIn(t, b, size: size, textScale: textScale);
    Future<void> tapKey(String k) async {
      await t.ensureVisible(find.byKey(Key(k)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(k)));
    }

    await tapKey('service-el');
    await pause(t);
    await tapKey('order-button');
    await pause(t);
    await tapKey('slot-14:00');
    await t.ensureVisible(find.byKey(const Key('street')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('street')), 'ул. Абая 1');
    await t.pump();
    await tapKey('check-request');
    await pause(t);
    await tapKey('send');
    await pause(t);
    b
      ..serverStatus = status
      ..priceList = withPrice ? [const PriceProposal(id: 'p1', kind: PriceKind.extra, title: 'Новый кабель', amountTenge: 12500, status: PriceStatus.proposed)] : [];
    await t.tap(find.byKey(const Key('check-status')));
    await pause(t);
    return b;
  }

  testWidgets('price: the proposed price is shown with Approve and Reject; approving sends the decision and shows the server answer', (t) async {
    final b = await arrivedWithPrice(t);
    expect(find.byKey(const Key('price-needs-decision')), findsOneWidget);
    await showPrice(t);
    expect(find.text(formatPrice(12500)), findsOneWidget);
    await showPrice(t);
    await t.tap(find.byKey(const Key('price-approve-p1')));
    await pause(t);
    expect(b.decisions, ['approve:p1']);
    expect(find.text('Вы согласились'), findsOneWidget);
    expect(find.byKey(const Key('price-approve-p1')), findsNothing);
  });

  testWidgets('price: reject asks for confirmation first; Back sends nothing', (t) async {
    final b = await arrivedWithPrice(t);
    await showPrice(t);
    await t.tap(find.byKey(const Key('price-reject-p1')));
    await t.pumpAndSettle();
    await t.tap(find.text('Назад'));
    await t.pumpAndSettle();
    expect(b.decisions, isEmpty);
    await t.tap(find.byKey(const Key('price-reject-p1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('price-reject-confirm')));
    await pause(t);
    expect(b.decisions, ['reject:p1']);
    expect(find.text('Вы отклонили'), findsOneWidget);
  });

  testWidgets('price: a stale or failed decision shows a message and reloads the truth', (t) async {
    final b = await arrivedWithPrice(t);
    b.decideError = const BookingApiException(409, 'invalid_state');
    b.priceList = [const PriceProposal(id: 'p1', kind: PriceKind.extra, title: 'Новый кабель', amountTenge: 12500, status: PriceStatus.withdrawn)];
    await showPrice(t);
    // the screen still shows the old list until reload; the tap hits the server and the screen reloads the truth
    await t.tap(find.byKey(const Key('price-approve-p1')));
    await pause(t);
    expect(find.text('Цена уже изменилась. Мы обновили данные.'), findsOneWidget);
    expect(find.text('Мастер отозвал'), findsOneWidget);
    expect(find.byKey(const Key('price-approve-p1')), findsNothing);
  });

  testWidgets('photos: an arrived order lists the uploaded photos; every tap asks for a fresh URL and a storage outage is said plainly', (t) async {
    final b = await arrivedWithPrice(t, withPrice: false, setup: (f) => f.photoList = const [BookingPhoto(id: 'p1', kind: 'after', sizeBytes: 3072)]);
    await t.ensureVisible(find.byKey(const Key('evidence-p1')));
    await t.pumpAndSettle();
    expect(find.text('Фото работ'), findsOneWidget);
    await t.tap(find.byKey(const Key('evidence-p1')));
    await pause(t);
    await t.tap(find.byKey(const Key('evidence-p1')));
    await pause(t);
    expect(b.viewedPhotos, ['p1', 'p1']);
    expect(find.text('Не удалось открыть фото.'), findsOneWidget);
  });

  testWidgets('photos: not shown before the specialist arrived', (t) async {
    await arrivedWithPrice(t, status: BookingStatus.confirmed, withPrice: false);
    expect(find.byKey(const Key('evidence-photos')), findsNothing);
  });

  testWidgets('price: 320dp at 200% text does not overflow', (t) async {
    await arrivedWithPrice(t, size: const Size(320, 568), textScale: 2);
    expect(t.takeException(), isNull);
  });

  Future<FakeBackend> completedOrder(WidgetTester t) => arrivedWithPrice(t, status: BookingStatus.completed, withPrice: false);

  Future<void> showFeedback(WidgetTester t) async {
    await t.drag(find.byType(ListView).first, const Offset(0, -500));
    await t.pumpAndSettle();
  }

  testWidgets('feedback: not shown before the order is completed', (t) async {
    await arrivedWithPrice(t);
    expect(find.byKey(const Key('feedback-section')), findsNothing);
  });

  testWidgets('feedback: a completed order can be rated once; the server answer is shown', (t) async {
    final b = await completedOrder(t);
    await showFeedback(t);
    await t.tap(find.byKey(const Key('fb-rate')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fb-submit')));
    await pause(t);
    expect(find.byKey(const Key('fb-error')), findsOneWidget, reason: 'no rating picked yet');
    expect(b.submittedReviews, isEmpty);
    await t.tap(find.byKey(const Key('star-4')));
    await t.enterText(find.byKey(const Key('fb-comment')), 'Хорошо');
    await t.tap(find.byKey(const Key('fb-submit')));
    await pause(t);
    expect(b.submittedReviews, ['4:Хорошо']);
    await showFeedback(t);
    expect(find.byKey(const Key('fb-review')), findsOneWidget);
    expect(find.text('★★★★☆'), findsOneWidget);
    expect(find.byKey(const Key('fb-rate')), findsNothing);
  });

  testWidgets('feedback: an already-reviewed answer closes the form and shows the saved review', (t) async {
    final b = await completedOrder(t);
    await showFeedback(t);
    await t.tap(find.byKey(const Key('fb-rate')));
    await t.pumpAndSettle();
    b
      ..reviewError = const BookingApiException(409, 'already_reviewed')
      ..reviewOnServer = const OrderReview(rating: 5);
    await t.tap(find.byKey(const Key('star-5')));
    await t.tap(find.byKey(const Key('fb-submit')));
    await pause(t);
    await showFeedback(t);
    expect(find.byKey(const Key('fb-review')), findsOneWidget);
  });

  testWidgets('feedback: reporting a problem needs a description, sends one report, then shows it as under review', (t) async {
    final b = await completedOrder(t);
    await showFeedback(t);
    await t.tap(find.byKey(const Key('fb-report')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fb-dispute-submit')));
    await pause(t);
    expect(find.byKey(const Key('fb-error')), findsOneWidget);
    expect(b.openedDisputes, isEmpty);
    await t.tap(find.byKey(const Key('reason-noShow')));
    await t.enterText(find.byKey(const Key('fb-description')), 'Мастер не приехал');
    await t.tap(find.byKey(const Key('fb-dispute-submit')));
    await pause(t);
    expect(b.openedDisputes, ['noShow:Мастер не приехал']);
    await showFeedback(t);
    expect(find.text('На рассмотрении'), findsOneWidget);
    expect(find.byKey(const Key('fb-dispute-exists')), findsOneWidget);
    expect(find.byKey(const Key('fb-report')), findsNothing);
  });

  testWidgets('feedback: a resolved report shows the decision and allows a new report', (t) async {
    final b = FakeBackend(services: [electrician])..disputeList = [const Dispute(id: 'd9', reason: DisputeReason.price, description: 'Дорого', status: DisputeStatus.resolved, resolution: 'Скидка 10%')];
    await signedIn(t, b);
    Future<void> tapKey(String k) async {
      await t.ensureVisible(find.byKey(Key(k)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(k)));
    }

    await tapKey('service-el');
    await pause(t);
    await tapKey('order-button');
    await pause(t);
    await tapKey('slot-14:00');
    await t.ensureVisible(find.byKey(const Key('street')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('street')), 'ул. Абая 1');
    await t.pump();
    await tapKey('check-request');
    await pause(t);
    await tapKey('send');
    await pause(t);
    b.serverStatus = BookingStatus.completed;
    await t.tap(find.byKey(const Key('check-status')));
    await pause(t);
    await showFeedback(t);
    expect(find.text('Решено'), findsOneWidget);
    expect(find.textContaining('Скидка 10%'), findsOneWidget);
    expect(find.byKey(const Key('fb-report')), findsOneWidget);
  });

  testWidgets('feedback: confirming the job once shows the confirmation and hides the button', (t) async {
    final b = await completedOrder(t);
    await showFeedback(t);
    expect(find.byKey(const Key('fb-confirm')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('fb-confirm')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fb-confirm')));
    await pause(t);
    expect(b.confirmCalls, hasLength(1));
    expect(find.byKey(const Key('fb-confirmed')), findsOneWidget);
    expect(find.byKey(const Key('fb-confirm')), findsNothing);
  });

  testWidgets('feedback: an already confirmed order shows the confirmation without a button', (t) async {
    await arrivedWithPrice(t, status: BookingStatus.completed, withPrice: false, setup: (f) => f.confirmedOnServer = true);
    await showFeedback(t);
    expect(find.byKey(const Key('fb-confirmed')), findsOneWidget);
    expect(find.byKey(const Key('fb-confirm')), findsNothing);
  });

  testWidgets('feedback: an open report hides the confirmation button (the server would answer 409)', (t) async {
    await arrivedWithPrice(t, status: BookingStatus.completed, withPrice: false,
        setup: (f) => f.disputeList = [const Dispute(id: 'd9', reason: DisputeReason.price, description: 'Дорого', status: DisputeStatus.open)]);
    await showFeedback(t);
    expect(find.byKey(const Key('fb-confirm')), findsNothing);
    expect(find.byKey(const Key('fb-confirmed')), findsNothing);
    expect(find.byKey(const Key('fb-dispute-exists')), findsOneWidget);
  });

  testWidgets('feedback: a failed confirmation shows an error and can be retried', (t) async {
    final b = await arrivedWithPrice(t, status: BookingStatus.completed, withPrice: false, setup: (f) => f.confirmError = StateError('offline'));
    await showFeedback(t);
    await t.ensureVisible(find.byKey(const Key('fb-confirm')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fb-confirm')));
    await pause(t);
    expect(find.byKey(const Key('fb-confirm-error')), findsOneWidget);
    expect(find.byKey(const Key('fb-confirmed')), findsNothing);
    b.confirmError = null;
    await t.ensureVisible(find.byKey(const Key('fb-confirm')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('fb-confirm')));
    await pause(t);
    expect(find.byKey(const Key('fb-confirmed')), findsOneWidget);
  });

  testWidgets('feedback: a load failure is shown with a retry, not as an empty section', (t) async {
    final b = await arrivedWithPrice(t, status: BookingStatus.completed, withPrice: false, setup: (f) => f.feedbackLoadError = StateError('offline'));
    await showFeedback(t);
    expect(find.byKey(const Key('fb-load-failed')), findsOneWidget);
    expect(find.byKey(const Key('fb-rate')), findsNothing);
    b.feedbackLoadError = null;
    await t.tap(find.byKey(const Key('fb-retry')));
    await pause(t);
    expect(find.byKey(const Key('fb-rate')), findsOneWidget);
  });
}

FilledButton tester(WidgetTester t, Key k) => t.widget<FilledButton>(find.byKey(k));
