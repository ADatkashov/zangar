/// Business domains of one signed-in account (Home Services, Beauty). A domain is a [WorkspaceModule]; the app registers
/// only the domains it has a backend for, [WorkspaceHost] opens the right one, and the switcher exists only for two or more.
library;

export 'src/controller.dart';
export 'src/domain.dart';
export 'src/host.dart';
export 'src/membership.dart';
export 'src/segments.dart';
export 'src/strings.dart';
export 'src/switcher.dart';
