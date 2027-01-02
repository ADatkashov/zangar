import 'package:zangar_design/zangar_design.dart' show ZV31;
import 'package:zangar_client/verticals/vertical_module.dart';
import 'package:zangar_client/shell/user_profile.dart';
import 'package:zangar_client/catalog/catalog_repository.dart';
import 'dart:async';

import 'package:zangar_client/shell/notification_center.dart';
import 'package:zangar_client/shell/support_center.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_push/zangar_push.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/booking/http_backend.dart' show BookingApiException;
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/booking/repository.dart';
import 'package:zangar_client/checkout/address_map.dart';
import 'package:zangar_client/checkout/checkout_api.dart';
import 'package:zangar_client/checkout/location.dart';
import 'package:zangar_client/checkout/photo_io.dart';
import 'package:zangar_client/disputes/threads_api.dart';
import 'package:zangar_client/home/home_api.dart';
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/service_details/details_api.dart';
import 'package:zangar_client/service_details/details_models.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import 'checkout_fakes.dart';
import 'orders_fakes.dart';
import 'support.dart';
import 'support/shell_steps.dart';

/// Test double for the (not yet existing) booking contract. It lives in tests only and is never wired into the app.
class FakeBackend implements ServiceCatalog, BookingApi, HomeApi, ServiceDetailsApi, CatalogRepository, CheckoutApi {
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
    submitted.add(d);
    return last = BookingRequest(id: 'r1', draft: d, status: BookingStatus.pending, orderNumber: 'Z-100001', priceType: d.service.priceType, priceFromTenge: d.service.priceFromTenge, photoCount: d.photoIds.length);
  }

  final submitted = <BookingDraft>[];

  // ---- Checkout (test data only) ----
  final reserved = <String>[];
  final confirmedPhotos = <String>[];
  final deletedPhotos = <String>[];
  Object? reserveError;
  Object? confirmPhotoError;
  Object? draftLoadError;
  Object? searchError;
  Object? reverseError;
  Map<String, Object?>? draft;
  int draftSaves = 0;
  int draftDeletes = 0;
  GeoPlace? reverseResult = const GeoPlace(label: 'ул. Абая 150, Алматы', street: 'ул. Абая 150', latitude: 43.2389, longitude: 76.8897);
  List<GeoPlace> searchResults = const [GeoPlace(label: 'ул. Абая 1, Алматы', street: 'ул. Абая 1', latitude: 43.24, longitude: 76.9)];
  String? lastSearch;
  GeoCity almaty = const GeoCity(slug: 'almaty', centerLatitude: 43.2389, centerLongitude: 76.8897, south: 43.12, west: 76.72, north: 43.42, east: 77.17);

  @override
  Future<PhotoTicket> reservePhoto(String contentType, int sizeBytes) async {
    if (reserveError != null) throw reserveError!;
    final id = 'ph${reserved.length + 1}';
    reserved.add(id);
    return PhotoTicket(id: id, uploadUrl: 'https://storage.test/$id');
  }

  @override
  Future<void> confirmPhoto(String id) async {
    if (confirmPhotoError != null) throw confirmPhotoError!;
    confirmedPhotos.add(id);
  }

  @override
  Future<void> deletePhoto(String id) async => deletedPhotos.add(id);

  @override
  Future<String> photoUrl(String id) async => 'https://storage.test/view/$id';

  @override
  Future<GeoCity> cityBounds(String city) async => almaty;

  @override
  Future<List<GeoPlace>> searchAddress(String query, {required String city, required String lang}) async {
    lastSearch = query;
    if (searchError != null) throw searchError!;
    return searchResults;
  }

  @override
  Future<GeoPlace?> reverse(double latitude, double longitude, {required String city, required String lang}) async {
    if (reverseError != null) throw reverseError!;
    return reverseResult;
  }

  @override
  Future<Map<String, Object?>?> loadDraft(String serviceId) async {
    if (draftLoadError != null) throw draftLoadError!;
    return draft;
  }

  @override
  Future<void> saveDraft(String serviceId, Map<String, Object?> d) async {
    draftSaves++;
    draft = d;
  }

  @override
  Future<void> deleteDraft(String serviceId) async {
    draftDeletes++;
    draft = null;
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
  Future<PriceProposal> decidePrice(String id, String priceId, {required bool approve, int? revision}) async {
    decisions.add('${approve ? 'approve' : 'reject'}:$priceId${revision == null ? '' : '@$revision'}');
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
  city: 'almaty',
);

/// 08:00 in Almaty (UTC+5), whatever the zone of the machine that runs the tests.
final fixedNow = DateTime.utc(2026, 12, 3, 3);

/// The orders double of the app built by the last [signedIn] call (tests read what the app sent to it).
FakeOrdersApi lastOrders = FakeOrdersApi();

Future<Harness> signedIn(WidgetTester t, FakeBackend? b,
    {Size size = const Size(400, 800), double textScale = 1, Widget Function(Widget)? wrap, Future<void> Function()? beforeSignIn, bool openServices = true, NotificationCenter? notifications, SupportCenter? support, PhotoPicker? picker, PhotoUploader? uploader, LocationSource? location, AddressMapBuilder? mapBuilder, FakeOrdersApi? orders, ThreadsApi? threads, UserProfile? profile, MapsLauncher? maps, RealtimeClient? realtime, ChatServices? chat, PushService? push, List<VerticalModule> modules = const [], String lang = 'ru'}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final h = Harness();
  lastOrders = orders ?? FakeOrdersApi();
  final app = b == null
      ? ZangarApp(verticals: VerticalRegistry(modules), controller: h.controller, chat: chat, push: push, now: () => fixedNow, notifications: notifications, support: support, realtime: realtime)
      : ZangarApp(verticals: VerticalRegistry(modules), controller: h.controller, chat: chat, push: push, catalog: b, api: b, now: () => fixedNow, notifications: notifications, support: support, picker: picker ?? FakePicker(), uploader: uploader ?? FakeUploader(), location: location ?? FakeLocation(), mapBuilder: mapBuilder ?? FakeMapHandle().builder, orders: lastOrders, threads: threads, ordersPoll: Duration.zero, profile: profile, maps: maps, realtime: realtime);
  await t.pumpWidget(wrap == null ? app : wrap(app));
  await h.controller.bootstrap();
  await t.pumpAndSettle();
  await beforeSignIn?.call();
  await nativeSignIn(t);
  // Guest Mode sign-in lands back on the profile tab it was pushed from; legacy flows expect Home.
  await t.tap(find.byKey(const Key('tab-home')));
  await pause(t);
  if (openServices) await openHomeServices(t);
  return h;
}

/// ZANGAR home -> the one catalog with a category chosen, so that the concrete services are listed.
Future<void> openHomeServices(WidgetTester t) async {
  await tapOnHome(t, 'all-categories');
  await pause(t);
  // A catalog that failed to load or is still loading has no chips to choose from.
  final chip = find.byKey(const Key('catalog-filter-k1'));
  if (chip.evaluate().isEmpty) return;
  await t.tap(chip);
  await pause(t);
}

Future<void> pause(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
  await t.pumpAndSettle();
}

/// Drives the checkout from the service list to the status screen: time, address typed by hand, confirm, "Отслеживать заказ".
Future<void> placeOrder(WidgetTester t, {String street = 'ул. Абая 1', String slot = '14:00'}) async {
  Future<void> tapKey(String k) async {
    await t.ensureVisible(find.byKey(Key(k)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(k)));
    await pause(t);
  }

  await tapKey('service-el');
  await tapKey('order-button');
  await tapKey('checkout-time');
  await tapKey('slot-$slot');
  await tapKey('checkout-address-row');
  await tapKey('checkout-address-field');
  await t.enterText(find.byKey(const Key('address-search')), street);
  await t.pump(const Duration(milliseconds: 600));
  await tapKey('use-manual');
  await tapKey('checkout-next'); // "Сохранить адрес": back to the checkout
  await tapKey('checkout-next'); // create the order
  await tapKey('checkout-next'); // "Отслеживать заказ"
}

void main() {
  testWidgets('real wiring: no booking API -> honest "not connected" state, no invented services', (t) async {
    await signedIn(t, null, openServices: false);
    expect(find.byKey(const Key('home-error')), findsOneWidget);
    expect(find.text('Сервис пока не подключён'), findsOneWidget);
    expect(find.byKey(const Key('banner-cta')), findsNothing); // no invented banners, categories or prices
    await openCatalogTab(t);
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
    // No filtered result list any more; the V2 "Popular services" grid under the categories may name the service.
    expect(find.byKey(Key('service-${electrician.id}')), findsNothing);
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

  testWidgets('checkout: service -> time -> address -> confirm -> order placed -> "Отслеживать заказ" opens the real order history', (t) async {
    final b = FakeBackend(services: [electrician]);
    final orders = FakeOrdersApi();
    await signedIn(t, b, orders: orders);
    // the server created the order: the order history reads it by id from the orders contract
    orders.orders_.add(FakeOrder('r1', number: 'Z-100001', status: BookingStatus.pending));
    await placeOrder(t);
    expect(b.submits, 1);
    expect(find.byKey(const Key('order-history')), findsOneWidget);
    expect(find.text('Ожидает подтверждения'), findsWidgets);
    expect(find.textContaining('Заказ создан'), findsOneWidget); // a real event, nothing is confirmed locally
    expect(find.text('Заказ принят в работу'), findsNothing);
  });

  testWidgets('slots error and requests tab states', (t) async {
    final b = FakeBackend(services: [electrician])..slotError = StateError('offline');
    await signedIn(t, b);
    await t.tap(find.byKey(const Key('service-el')));
    await pause(t);
    await t.tap(find.byKey(const Key('order-button')));
    await pause(t);
    await t.tap(find.byKey(const Key('checkout-time')));
    await pause(t);
    expect(find.byKey(const Key('slots-error')), findsOneWidget);
    await t.tapAt(const Offset(200, 40)); // close the sheet
    await pause(t);
    await t.tap(find.byKey(const Key('checkout-back')));
    await pause(t);
    await t.tap(find.byKey(const Key('details-back')));
    await pause(t);
    await t.tap(find.byKey(const Key('catalog-back'))); // catalog -> ZANGAR home
    await pause(t);
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    expect(find.byKey(const Key('orders-empty')), findsOneWidget);
    expect(find.text('Активных заказов пока нет'), findsOneWidget);
  });

  testWidgets('dark mode: system dark brightness uses the dark design tokens and the flow does not overflow', (t) async {
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    final b = FakeBackend(services: [electrician]);
    await signedIn(t, b);
    final scaffold = t.widget<Scaffold>(find.byType(Scaffold).first);
    // The first Scaffold is the signed-in shell, which paints the dark Home page colour.
    expect(scaffold.backgroundColor ?? Theme.of(t.element(find.byType(Scaffold).first)).scaffoldBackgroundColor, ZV31.clientDark.bg);
    expect(Theme.of(t.element(find.byType(Scaffold).first)).brightness, Brightness.dark);
    await t.ensureVisible(find.byKey(const Key('service-el')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('service-el')));
    await pause(t);
    expect(t.takeException(), isNull);
  });
}
