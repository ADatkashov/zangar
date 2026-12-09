import 'package:flutter/widgets.dart';

import '../home/home_controller.dart';
import 'address_book.dart';
import 'app_settings.dart';
import 'notification_center.dart';
import 'support_center.dart';
import 'user_profile.dart';

/// Gives the shell screens the user's settings and local address book.
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.settings, required this.addresses, required this.profile, required this.notifications, required this.support, required this.home, required super.child});

  final AppSettings settings;
  final AddressBook addresses;
  final UserProfile profile;
  final NotificationCenter notifications;
  final SupportCenter support;
  final HomeController home;

  static ShellScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ShellScope>()!;

  @override
  bool updateShouldNotify(ShellScope old) => settings != old.settings || addresses != old.addresses || profile != old.profile || notifications != old.notifications || support != old.support || home != old.home;
}
