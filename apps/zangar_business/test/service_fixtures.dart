import 'dart:typed_data';

import 'package:zangar_business/services/services_api.dart';
import 'package:zangar_business/ui/service_photos.dart';

OfferService offer({String id = 'o1', int price = 8000, bool active = true}) => OfferService(
  id: id,
  title: 'Электрик',
  summary: 'На дом',
  priceFrom: price,
  masterName: 'Ерлан',
  included: const ['Выезд'],
  workStart: '09:00',
  workEnd: '13:00',
  slotMinutes: 60,
  active: active,
);

class FakeServices implements ServicesApi {
  FakeServices([List<OfferService>? items]) : items = items ?? [];
  List<OfferService> items;
  Object? listError;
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
  );

  @override
  Future<OfferService> create(OfferInput input) async {
    calls.add('create:${input.title}:${input.priceFrom}');
    if (saveError != null) throw saveError!;
    final o = _from('n${items.length + 1}', input, true);
    items = [...items, o];
    return o;
  }

  @override
  Future<OfferService> update(String id, OfferInput input) async {
    calls.add('update:$id:${input.priceFrom}:${input.workStart}:${input.categoryId}');
    if (saveError != null) throw saveError!;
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
    final o = OfferService(
      id: id,
      title: old.title,
      summary: old.summary,
      priceFrom: old.priceFrom,
      masterName: old.masterName,
      included: old.included,
      workStart: old.workStart,
      workEnd: old.workEnd,
      slotMinutes: old.slotMinutes,
      active: active,
    );
    items = [for (final x in items) x.id == id ? o : x];
    return o;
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
