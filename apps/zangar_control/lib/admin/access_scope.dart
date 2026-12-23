import 'package:flutter/widgets.dart';

import 'access.dart';

/// Makes the operator's permissions available to screens below the shell without threading a parameter through
/// every widget. Without a scope (tests, builds without the admin API) nothing is hidden: the server stays the
/// authority and answers 403, which the screens show as «no permission».
class AccessScope extends InheritedNotifier<ControlAccess> {
  const AccessScope({
    super.key,
    required ControlAccess access,
    required super.child,
  }) : super(notifier: access);

  static ControlAccess? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AccessScope>()?.notifier;

  /// True when [permission] is granted, or when this build has no admin API to ask (tests). While the profile loads or fails, guarded controls stay hidden.
  static bool can(BuildContext context, String permission) {
    final access = maybeOf(context);
    if (access == null || (access.admin == null && access.me == null)) {
      return true;
    }
    return access.can(permission);
  }

  /// The signed-in operator's subject (`GET /control/me`), null when unknown.
  static String? subject(BuildContext context) => maybeOf(context)?.me?.subject;
}
