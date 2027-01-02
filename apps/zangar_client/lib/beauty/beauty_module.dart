import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_push/zangar_push.dart';

import '../checkout/location.dart';
import '../orders/orders_models.dart' show OrdersTab;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort, formatTime;
import '../verticals/vertical_module.dart';
import 'appointment_card.dart';
import 'appointment_screen.dart';
import 'salon_screen.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'catalog_screen.dart';
import 'favorites_view.dart';
import 'hide_contact_row.dart';

/// The Beauty direction as the shell sees it.
class BeautyModule extends VerticalModule {
  BeautyModule(ClientBeautyApi api, {LocationSource location = const SystemLocationSource()}) : store = BeautyStore(api, location: location) {
    store.addListener(notifyListeners);
    // Set here so the visit screen can offer the salon again without importing it (an import cycle).
    store.salonPage = (salonId) => SalonScreen(store: store, salonId: salonId);
    unawaited(store.loadStatus());
  }

  @override
  bool get available => store.enabled;

  static const domain = 'beauty';

  final BeautyStore store;

  @override
  String get code => domain;

  @override
  String label(Strings s) => s['beOrderBeauty'];

  @override
  bool get ordersLoading => store.loading;
  @override
  bool get ordersFailed => store.failed;

  @override
  int get activeOrders => store.appointments.where((a) => BeautyStore.tabOf(a.visit.status) == OrdersTab.active).length;

  @override
  Future<void> refresh(String lang, {required bool signedIn}) => store.refresh(lang, signedIn: signedIn);

  @override
  List<VerticalOrder> orders(BuildContext context, OrdersTab tab) => [
        for (final a in store.appointments)
          if (BeautyStore.tabOf(a.visit.status) == tab) VerticalOrder(at: a.visit.start, card: BeautyOrderCard(store: store, appointment: a)),
      ];

  @override
  bool get hasMoreOrders => store.hasMore;

  @override
  Future<void> loadMoreOrders() => store.loadMore();

  @override
  int get unread => store.feed.unread;

  @override
  List<VerticalNotice> notices(Strings s) => [for (final n in store.feed.items) _notice(s, n)];

  /// V3.1 171:306382: the salon and the visit time stand under the title. The feed has neither, so they come from the
  /// loaded visit; a visit that is not loaded keeps the service and the event time.
  VerticalNotice _notice(Strings s, BeautyEvent n) {
    final visit = store.appointments.where((a) => a.visit.id == n.appointmentId).firstOrNull;
    // A new amount for a finished visit reads «Визит выполнен», with the proposal under it.
    final done = n.action == 'price_propose' && n.status == 'completed';
    return VerticalNotice(
      id: 'beauty-${n.id}',
      at: n.at,
      read: n.read,
      title: done ? s['beNoticeVisitDone'] : noticeText(s, n),
      body: done
          ? noticeText(s, n)
          : visit == null
              ? n.title
              : '${visit.partnerName} · ${formatDayShort(s.lang, visit.visit.start)}, ${formatTime(visit.visit.start)}',
      showTime: !done && visit == null,
      icon: switch (n.status) {
        'completed' => Icons.person_outline_rounded,
        'cancelled' || 'declined' || 'no_show' => Icons.cancel_outlined,
        'pending' => Icons.schedule_rounded,
        _ => Icons.send_outlined,
      },
      open: (context) => openAppointment(Navigator.of(context), store, n.appointmentId),
    );
  }

  @override
  Future<void> markNoticesRead() => store.markNoticesRead();

  @override
  void openCatalog(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BeautyCatalogScreen(store: store)));
  }

  @override
  String favoritesLabel(Strings s) => s['beFavTab'].replaceAll('{n}', '${store.favoriteSalons?.length ?? 0}');

  @override
  Widget favorites(BuildContext context) => BeautyFavoritesView(store: store);

  // A failed load keeps the tab: its retry is the only way to the saved salons then.
  @override
  bool get hasFavorites => (store.favoriteSalons?.isNotEmpty ?? false) || store.favoritesFailed;

  @override
  Future<void> loadFavorites() => store.loadFavorites();

  @override
  List<Widget> privacyRows(BuildContext context) => [HideContactRow(store: store)];

  @override
  bool openPush(NavigatorState navigator, PushMessage message) {
    final id = message.targetId;
    if (message.domain != domain || id == null || id.isEmpty) return false;
    openAppointment(navigator, store, id);
    return true;
  }

  @override
  void signedOut() => store.signedOut();

  @override
  void dispose() {
    store.removeListener(notifyListeners);
    super.dispose();
  }
}
