import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_push/zangar_push.dart';

import '../shell/app_settings.dart';
import 'alerts/bell.dart';
import 'alerts/notifications_screen.dart';
import 'beauty_strings.dart';
import 'booking_screen.dart';
import 'calendar/bookings_tab.dart';
import 'calendar/calendar_tab.dart';
import 'home_tab.dart';
import 'media/beauty_media.dart';
import 'more_tab.dart';
import 'team_tab.dart';
import '../ui/v31_work_theme.dart';

/// The salon cabinet: the Beauty workspace of ZANGAR Business.
class BeautyShell extends StatefulWidget {
  const BeautyShell({super.key, required this.api, required this.settings, required this.onSignOut, this.media = const BeautyMedia(),
      this.push, this.opening});
  final BeautyApi api;
  final BeautyMedia media;
  final PushService? push;

  /// A tapped salon notification: the appointment to open ('' opens the feed). Consumed once.
  final ValueNotifier<String?>? opening;
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  State<BeautyShell> createState() => _BeautyShellState();
}

class _BeautyShellState extends State<BeautyShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    widget.opening?.addListener(_openTarget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openTarget());
  }

  @override
  void dispose() {
    widget.opening?.removeListener(_openTarget);
    super.dispose();
  }

  void _openTarget() {
    final target = widget.opening?.value;
    if (!mounted || target == null) return;
    widget.opening!.value = null;
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => target.isEmpty ? SalonNotificationsScreen(api: widget.api) : BookingScreen(api: widget.api, id: target)));
  }

  void _select(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        body: switch (_tab) {
          0 => BeautyHomeTab(api: widget.api, openBookings: () => _select(1), actions: [NotificationBell(api: widget.api)]),
          1 => BookingsTab(api: widget.api, actions: [NotificationBell(api: widget.api)]),
          2 => CalendarTab(api: widget.api, actions: [NotificationBell(api: widget.api)]),
          3 => TeamTab(api: widget.api, media: widget.media, actions: [NotificationBell(api: widget.api)]),
          _ => MoreTab(
              api: widget.api,
              settings: widget.settings,
              onSignOut: widget.onSignOut,
              media: widget.media,
              push: widget.push,
              actions: [NotificationBell(api: widget.api)]),
        },
        bottomNavigationBar: V31WorkTheme(child: ZV31NavBar.work(
          index: _tab,
          onSelected: _select,
          items: [
            ZV31NavItem(ZV31Glyph.inbox, s['navToday'], key: const Key('beauty-tab-home')),
            ZV31NavItem(ZV31Glyph.list, s['navRecords'], key: const Key('beauty-tab-bookings')),
            ZV31NavItem(ZV31Glyph.calendar, s['navCalendar'], key: const Key('beauty-tab-calendar')),
            ZV31NavItem(ZV31Glyph.team, s['navTeam'], key: const Key('beauty-tab-team')),
            ZV31NavItem(ZV31Glyph.store, s['navProfile'], key: const Key('beauty-tab-more')),
          ],
        )),
      ),
    );
  }
}
