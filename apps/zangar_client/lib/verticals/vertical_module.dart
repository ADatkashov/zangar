import 'package:material_ui/material_ui.dart';
import 'package:zangar_push/zangar_push.dart';

import '../orders/orders_models.dart' show OrdersTab;
import '../ui/strings.dart';

/// A visit of another direction shown in the unified "Заказы" tab.
class VerticalOrder {
  const VerticalOrder({required this.at, required this.card});
  final DateTime at;
  final Widget card;
}

/// A row of the notifications screen contributed by a direction.
class VerticalNotice {
  const VerticalNotice({required this.id, required this.at, required this.read, required this.title, required this.body, required this.open, this.icon = Icons.notifications_none, this.showTime = true});
  final String id;
  final DateTime at;
  final bool read;
  final String title;
  final String body;
  final IconData icon;

  /// Whether the event time follows [body]; false when the body already names a time or needs none.
  final bool showTime;
  final void Function(BuildContext context) open;
}

/// A direction of the super app (Beauty, ...). The shell knows only this interface: Home, "Заказы", favourites,
/// notifications, profile and push ask the registry and never branch on a direction code.
abstract class VerticalModule extends ChangeNotifier {
  /// Server code of the direction (`/api/v1/verticals`).
  String get code;

  /// False while the direction's own server has it switched off.
  bool get available => true;

  /// Name of the filter chip in the unified lists.
  String label(Strings s);

  void openCatalog(BuildContext context);

  /// Re-reads the client's own data (visits, notices, favourites). No-op for a guest.
  Future<void> refresh(String lang, {required bool signedIn});

  bool get ordersLoading;
  bool get ordersFailed;
  int get activeOrders;
  List<VerticalOrder> orders(BuildContext context, OrdersTab tab);

  /// Older visits the server still holds.
  bool get hasMoreOrders => false;
  Future<void> loadMoreOrders() async {}

  int get unread;
  List<VerticalNotice> notices(Strings s);
  Future<void> markNoticesRead();

  /// The tab of the favourites screen.
  String favoritesLabel(Strings s);
  Widget favorites(BuildContext context);

  /// Whether the favourites screen offers this direction's tab: V3.1 127:104328 draws none, so a direction with
  /// nothing saved gets no tab.
  bool get hasFavorites => true;

  /// Asked when the favourites screen opens, so [hasFavorites] is known.
  Future<void> loadFavorites() async {}

  /// The direction's consent and personal-data rows of Settings → Privacy, for a signed-in client.
  List<Widget> privacyRows(BuildContext context);

  /// True when [message] belongs to this direction and was opened.
  bool openPush(NavigatorState navigator, PushMessage message);

  /// The account signed out or changed: forget everything personal.
  void signedOut();
}

/// The directions this build ships.
class VerticalRegistry extends ChangeNotifier {
  VerticalRegistry([this.modules = const []]) {
    for (final m in modules) {
      m.addListener(notifyListeners);
    }
  }

  final List<VerticalModule> modules;

  /// Makes this registry visible to every route below.
  Widget provide(Widget child) => VerticalScope(registry: this, child: child);

  bool get isEmpty => modules.isEmpty;
  Set<String> get codes => {for (final m in modules) m.code};
  bool available(String code) => byCode(code)?.available ?? true;
  VerticalModule? byCode(String code) => modules.where((m) => m.code == code).firstOrNull;
  int get unread => modules.fold(0, (n, m) => n + m.unread);

  Future<void> refresh(String lang, {required bool signedIn}) =>
      Future.wait([for (final m in modules) m.refresh(lang, signedIn: signedIn)]);

  bool openPush(NavigatorState navigator, PushMessage message) => modules.any((m) => m.openPush(navigator, message));

  void signedOut() {
    for (final m in modules) {
      m.signedOut();
    }
  }

  @override
  void dispose() {
    for (final m in modules) {
      m.removeListener(notifyListeners);
    }
    super.dispose();
  }
}

/// A build without extra directions gets an empty registry.
VerticalRegistry orNoVerticals(VerticalRegistry? registry) => registry ?? VerticalRegistry();

class VerticalScope extends InheritedNotifier<VerticalRegistry> {
  const VerticalScope({super.key, required VerticalRegistry registry, required super.child}) : super(notifier: registry);

  static final _empty = VerticalRegistry();

  static VerticalRegistry of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<VerticalScope>()?.notifier ?? _empty;

  /// Without a dependency: for initState and callbacks.
  static VerticalRegistry read(BuildContext context) => context.getInheritedWidgetOfExactType<VerticalScope>()?.notifier ?? _empty;
}
