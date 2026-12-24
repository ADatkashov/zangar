import 'package:material_ui/material_ui.dart';

import 'employee_profile_scope.dart';
import 'employee_screen.dart';

/// Makes the employee profile reachable from every screen below [child].
Widget withEmployeeProfile(Widget child) => EmployeeProfileScope(
  open: (context, api, specialist) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EmployeeScreen(api: api, specialist: specialist))),
  child: child,
);
