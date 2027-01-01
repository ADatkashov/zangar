import 'dart:typed_data';

import 'package:zangar_business/services/services_api.dart';
import 'package:zangar_business/ui/service_photos.dart';

OfferService offer({
  String id = 'o1',
  int price = 8000,
  bool active = true,
  bool archived = false,
  String moderation = 'approved',
  String title = 'Электрик',
  ServiceType type = ServiceType.home,
  int visitFee = 0,
  List<ServiceAddon> addons = const [],
  String? category = 'c1',
}) => OfferService(
  id: id,
  categoryId: category,
  title: title,
  summary: 'На дом',
  priceFrom: price,
  masterName: 'Ерлан',
  included: const ['Выезд'],
  workStart: '09:00',
  workEnd: '13:00',
  slotMinutes: 60,
  active: active,
  archived: archived,
  moderationState: moderation,
  serviceType: type,
  visitFee: visitFee,
  addons: addons,
);

class FakeServices implements ServicesApi {
  FakeServices([List<OfferService>? items]) : items = items ?? [];
  List<OfferService> items;
  Object? listError;
  OfferInput? lastInput;
  Object? saveError;
  Object? galleryError;
  final calls = <String>[];
  final galleryRequests = <String>[];
  final galleryConfirmed = <String>[];
  List<GalleryImage> galleryData = const [];
  Object? galleryListError;
  final galleryDeleted = <String>[];

  @override
  Future<List<ServiceCategory>> categories() async => const [
    ServiceCategory(id: 'c1', titleRu: 'Электрика', titleKk: 'Электрика', titleEn: 'Electrical'),
  ];

  /// The company city of the fake profile; null makes the wizard ask for one.
  String? companyCity = 'astana';
  Object? citiesError;
  List<CityOption> cityList = const [CityOption('astana', 'Астана'), CityOption('shymkent', 'Шымкент')];
  final cityLangs = <String>[];

  @override
  Future<String?> listingCity() async => companyCity;

  @override
  Future<List<CityOption>> cities(String lang) async {
    cityLangs.add(lang);
    if (citiesError != null) throw citiesError!;
    return cityList;
  }

  @override
  Future<List<OfferService>> list() async {
    if (listError != null) throw listError!;
    return List.of(items);
  }

  OfferService _from(String id, OfferInput i, bool active) => OfferService(
    id: id,
    title: i.title.trim(),
    summary: i.summary.trim(),
    priceFrom: i.priceFrom,
    masterName: i.masterName.trim(),
    included: i.included,
    workStart: i.workStart,
    workEnd: i.workEnd,
    slotMinutes: i.slotMinutes,
    active: active,
    categoryId: i.categoryId,
    serviceType: i.serviceType,
    visitFee: i.visitFee,
  );

  @override
  Future<OfferService> create(OfferInput input) async {
    calls.add('create:${input.title}:${input.priceFrom}');
    lastInput = input;
    if (saveError != null) throw saveError!;
    final o = _from('n${items.length + 1}', input, true);
    items = [...items, o];
    return o;
  }

  @override
  Future<OfferService> update(String id, OfferInput input) async {
    calls.add('update:$id:${input.priceFrom}:${input.workStart}:${input.categoryId}');
    lastInput = input;
    if (saveError != null) throw saveError!;
    if (items.firstWhere((x) => x.id == id).archived) throw const ServicesApiException(409, 'service_archived');
    final o = _from(id, input, items.firstWhere((x) => x.id == id).active);
    items = [for (final x in items) x.id == id ? o : x];
    return o;
  }

  @override
  Future<GalleryUpload> requestGalleryUpload(String serviceId, {required String contentType, required int sizeBytes}) async {
    galleryRequests.add('$serviceId:$contentType:$sizeBytes');
    if (galleryError != null) throw galleryError!;
    return GalleryUpload(uploadUrl: 'https://storage.test/put/$serviceId', revision: 'aaaaaaaaaaaa');
  }

  @override
  Future<void> confirmGalleryUpload(
    String serviceId, {
    required String contentType,
    required int sizeBytes,
    required String revision,
  }) async {
    galleryConfirmed.add('$serviceId:$revision:$contentType:$sizeBytes');
    if (galleryError != null) throw galleryError!;
  }

  @override
  Future<List<GalleryImage>> gallery(String serviceId) async {
    if (galleryListError != null) throw galleryListError!;
    return List.of(galleryData);
  }

  @override
  Future<void> deleteGalleryImage(String serviceId, String imageId) async {
    galleryDeleted.add('$serviceId:$imageId');
    galleryData = [
      for (final g in galleryData)
        if (g.id != imageId) g,
    ];
  }

  ServiceStats? statsData;
  Object? statsError;

  @override
  Future<ServiceStats> serviceStats(String serviceId) async {
    if (statsError != null) throw statsError!;
    return statsData ??
        ServiceStats(
          serviceId: serviceId,
          ordersTotal: 0,
          completedOrders: 0,
          activeOrders: 0,
          cancelledOrders: 0,
          declinedOrders: 0,
        );
  }

  @override
  Future<OfferService> setActive(String id, {required bool active}) async {
    calls.add('active:$id:$active');
    if (saveError != null) throw saveError!;
    final old = items.firstWhere((x) => x.id == id);
    if (old.archived) throw const ServicesApiException(409, 'service_archived');
    return _put(old.copyWith(active: active));
  }

  OfferService _put(OfferService o) {
    items = [for (final x in items) x.id == o.id ? o : x];
    return o;
  }

  @override
  Future<OfferService> archive(String id) async {
    calls.add('archive:$id');
    if (saveError != null) throw saveError!;
    return _put(items.firstWhere((x) => x.id == id).copyWith(archived: true, active: false));
  }

  @override
  Future<OfferService> restore(String id) async {
    calls.add('restore:$id');
    if (saveError != null) throw saveError!;
    return _put(items.firstWhere((x) => x.id == id).copyWith(archived: false, active: false));
  }

  List<ServiceAddon>? addonsSaved;
  Object? addonsError;

  @override
  Future<OfferService> replaceAddons(String id, List<ServiceAddon> list) async {
    calls.add('addons:$id:${list.length}');
    if (addonsError != null) throw addonsError!;
    addonsSaved = list;
    return _put(items.firstWhere((x) => x.id == id).copyWith(addons: list));
  }

  ServiceAnalytics? analyticsData;
  Object? analyticsError;
  final analyticsDays = <int>[];

  @override
  Future<ServiceAnalytics> analytics(String serviceId, {int days = 30}) async {
    analyticsDays.add(days);
    if (analyticsError != null) throw analyticsError!;
    return analyticsData ?? ServiceAnalytics(serviceId: serviceId, days: days, views: 0, orders: 0, completed: 0, cancelled: 0, declined: 0, revenueTenge: 0, daily: const []);
  }
}

class FakePhotoPicker implements ServicePhotoPicker {
  FakePhotoPicker(this.bytes);
  final Uint8List bytes;
  @override
  Future<PickedServicePhoto?> pick() async =>
      PickedServicePhoto(bytes, sniffGalleryImageType(bytes) ?? 'application/octet-stream');
}

class FakePhotoUploader implements ServicePhotoUploader {
  final puts = <String>[];
  Object? error;
  @override
  Future<void> put(String url, Uint8List bytes, String contentType) async {
    puts.add('$url:$contentType:${bytes.length}');
    if (error != null) throw error!;
  }
}
