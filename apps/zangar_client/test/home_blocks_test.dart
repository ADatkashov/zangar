import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/http_backend.dart' show BookingApiException;
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/home/home_api.dart';
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/search/search_models.dart' show CatalogMaster;

import 'package:zangar_client/ui/strings_booking.dart' show formatPrice;

import 'booking_test.dart' show FakeBackend, pause, signedIn;

/// A backend that also serves the "All" pages, masters and history.
class _Browse extends FakeBackend implements HomeBrowseApi {
  _Browse() : super(services: const [ServiceOffer(id: 'faucet', title: 'Установка смесителя', summary: 's', priceFromTenge: 6000, masterName: 'м')]);

  final viewed = <String>[];
  final marked = <String>{};
  final pages = <int>[];
  Object? markError;

  @override
  Future<HomeData> homeInCity(String lang, String? city) => home(lang);
  @override
  Future<HomeData> homeWithRecent(String lang, String? city, List<String> recent) => home(lang);

  @override
  Future<HomeSectionPage> section(String key, {required String lang, String? city, int page = 0, List<String> recent = const []}) async {
    pages.add(page);
    return HomeSectionPage(
      items: [for (var i = 0; i < 20; i++) HomeCard(id: '$key-$page-$i', title: 'Услуга $page/$i', priceFromTenge: 1000 + i, favorite: false)],
      hasMore: page == 0,
    );
  }

  @override
  Future<HomeMasterProfile> master(String id, {required String lang, String? city}) async => HomeMasterProfile(
        master: _master,
        experienceYears: 5,
        partnerName: 'Partner',
        services: const [HomeCard(id: 'faucet', title: 'Установка смесителя', priceFromTenge: 6000, favorite: false)],
      );

  @override
  Future<void> setMasterFavorite(String masterId, bool favorite) async {
    if (markError != null) throw markError!;
    favorite ? marked.add(masterId) : marked.remove(masterId);
  }

  @override
  Future<void> recordView(String serviceId) async => viewed.add(serviceId);
}

const _master = HomeMaster(master: CatalogMaster(id: 'm1', name: 'Ерлан С.', specialty: 'Сантехник', verified: true, rating: 4.9, reviewCount: 127));
const _card = HomeCard(id: 'faucet', title: 'Установка смесителя', priceFromTenge: 5400, originalPriceTenge: 6000, favorite: false, priceType: 'fixed');

HomeData _data(List<HomeSection>? sections, List<HomeCard>? seasonal) => HomeData(
      city: const HomeCity(slug: 'almaty', name: 'Алматы'),
      unread: 0,
      sections: sections,
      popular: const [HomeCard(id: 'p', title: 'Монтаж освещения', priceFromTenge: 5000, favorite: false)],
      masters: const [_master],
      seasonal: seasonal ?? const [HomeCard(id: 's', title: 'Утепление окон', priceFromTenge: 6000, favorite: false)],
      offers: const [HomeOffer(id: 'o', serviceId: 'faucet', serviceTitle: 'Установка смесителя', percent: 10, priceFromTenge: 5400, originalPriceTenge: 6000)],
      recommended: const [_card],
      repeats: [HomeRepeat(orderId: 'r', serviceId: 'faucet', title: 'Установка смесителя', orderedAt: DateTime(2025, 1, 12), categoryIcon: 'plumbing')],
    );

Future<_Browse> _open(WidgetTester t, {List<HomeSection>? sections, List<HomeCard>? seasonal}) async {
  final b = _Browse()..homeData = _data(sections, seasonal);
  await signedIn(t, b, openServices: false, size: const Size(400, 2400));
  await pause(t);
  return b;
}

void main() {
  testWidgets('the blocks show real content in the reference order; empty ones are absent', (t) async {
    await _open(t);
    final order = ['Популярные услуги', 'Повторить заказ', 'Специальные предложения', 'Мастера рядом', 'Сезонные услуги'];
    var above = double.negativeInfinity;
    for (final title in order) {
      final y = t.getTopLeft(find.text(title)).dy;
      expect(y, greaterThan(above), reason: title);
      above = y;
    }
    expect(find.text('Заказ от 12 января 2025'), findsOneWidget);
    expect(find.text('Рекомендуемые услуги'), findsNothing);
    expect(find.text('Недавно просмотренные'), findsNothing);
    expect(find.text('Новые услуги'), findsNothing);
  });

  testWidgets('the server order wins and a switched-off block is not drawn', (t) async {
    await _open(t, sections: const [HomeSection('seasonal', title: 'Зима'), HomeSection('popular')]);
    expect(t.getTopLeft(find.text('Зима')).dy, lessThan(t.getTopLeft(find.text('Популярные услуги')).dy));
    expect(find.text('Мастера рядом'), findsNothing);
    expect(find.byKey(const Key('all-categories')), findsNothing);
  });

  testWidgets('a special offer shows its percent and the card keeps the old price struck through', (t) async {
    await _open(t, sections: const [HomeSection('offers'), HomeSection('seasonal'), HomeSection('recommended')], seasonal: const [_card]);
    expect(find.text('Скидка 10%'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('offer-o')), matching: find.text('Установка смесителя')), findsOneWidget);
    // The offer card and the seasonal row both show the old price; the recommended block is not on the frames.
    expect(find.textContaining(formatPrice(6000), findRichText: true), findsNWidgets(2));
  });

  testWidgets('"All" opens the block page by page', (t) async {
    final b = await _open(t, sections: const [HomeSection('popular')]);
    await t.tap(find.byKey(const Key('all-popular')));
    await pause(t);
    expect(find.byKey(const Key('section-screen')), findsOneWidget);
    expect(find.text('Услуга 0/0'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Услуга 1/19'), 600, scrollable: find.byType(Scrollable).last, maxScrolls: 60);
    expect(b.pages, [0, 1]);
  });

  testWidgets('a master row opens the profile; its heart saves and rolls back on failure', (t) async {
    final b = await _open(t, sections: const [HomeSection('masters')]);
    expect(find.byKey(const Key('favorite-toggle')), findsNothing);
    await t.tap(find.text('Ерлан С.'));
    await pause(t);
    expect(find.byKey(const Key('master-screen')), findsOneWidget);
    expect(find.text('Услуги мастера'), findsOneWidget);
    expect(find.text('Проверенный мастер'), findsOneWidget);
    final heart = find.byKey(const Key('master-favorite'));
    await t.tap(heart);
    await pause(t);
    expect(b.marked, {'m1'});
    b.markError = const BookingApiException(500, 'http_500');
    await t.tap(heart);
    await pause(t);
    expect(find.descendant(of: heart, matching: find.byIcon(Icons.favorite_rounded)), findsOneWidget);
  });

  testWidgets('opening a service is reported as viewed', (t) async {
    final b = await _open(t, sections: const [HomeSection('seasonal')], seasonal: const [_card]);
    await t.tap(find.text('Установка смесителя'));
    await pause(t);
    expect(find.byKey(const Key('details-title')), findsOneWidget);
    expect(b.viewed, ['faucet']);
  });

  testWidgets('"All" of the masters opens the master search', (t) async {
    await _open(t, sections: const [HomeSection('masters')]);
    await t.tap(find.byKey(const Key('all-masters')));
    await pause(t);
    expect(find.byKey(const Key('search-screen')), findsOneWidget);
  });

  testWidgets('Home leaves out the "new services" block the frames do not draw', (t) async {
    await _open(t, sections: const [HomeSection('new'), HomeSection('popular')]);
    expect(find.text('Новые услуги'), findsNothing);
    expect(find.text('Популярные услуги'), findsOneWidget);
  });

  test('the server answer is read as it is sent', () {
    final d = HomeData.fromJson({
      'city': {'slug': 'almaty', 'name': 'Алматы'},
      'unreadNotifications': 0,
      'sections': [
        {'key': 'masters', 'limit': 2, 'title': null},
      ],
      'banners': <Object>[],
      'categories': <Object>[],
      'popular': <Object>[],
      'masters': [
        {'id': 'm', 'name': 'Ерлан С.', 'photoUrl': null, 'specialty': null, 'verified': false, 'rating': null, 'reviewCount': 0, 'favorite': true},
      ],
      'repeatOrders': [
        {'orderId': 'r', 'serviceId': 's', 'title': 't', 'orderedAt': '2025-01-12T10:00:00+05:00', 'categoryIcon': null},
      ],
    });
    expect(d.sections.single.key, 'masters');
    expect(d.masters.single.favorite, isTrue);
    expect(d.repeats.single.orderedAt.day, 12);
    expect(d.seasonal, isEmpty);
  });
}
