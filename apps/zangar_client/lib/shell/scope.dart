import 'package:flutter/widgets.dart';

import '../auth/auth_controller.dart';
import '../booking/repository.dart';
import '../home/home_controller.dart';
import '../service_details/details_api.dart';
import 'address_book.dart';
import 'app_settings.dart';
import 'notification_center.dart';
import 'support_center.dart';
import 'user_profile.dart';

/// Gives the shell screens the user's settings and local address book.
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.settings, required this.addresses, required this.profile, required this.notifications, required this.support, required this.home, this.details = const NotConnectedBackend(), this.auth, this.openMaster, required super.child});

  final AppSettings settings;
  final AddressBook addresses;
  final UserProfile profile;
  final NotificationCenter notifications;
  final SupportCenter support;
  final HomeController home;

  /// Server side of the service details screen.
  final ServiceDetailsApi details;

  /// Auth state for guest-mode guards (null in legacy harnesses: treated as signed-in).
  final AuthController? auth;

  /// Opens a master's profile. Handed down by the app so the details screen does not import the profile screen,
  /// which leads back to it (an import cycle).
  final Future<void> Function(BuildContext context, String masterId)? openMaster;

  static ShellScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ShellScope>()!;

  @override
  bool updateShouldNotify(ShellScope old) => settings != old.settings || addresses != old.addresses || profile != old.profile || notifications != old.notifications || support != old.support || home != old.home || details != old.details || auth != old.auth;
}
