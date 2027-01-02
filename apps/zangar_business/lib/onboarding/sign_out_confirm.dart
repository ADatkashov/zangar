import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/order_v31.dart';
import '../ui/v31_work_theme.dart';
import 'onboarding_text.dart';

/// The first step's arrow leaves the account and drops what was typed, so it asks first.
Future<void> confirmSignOut(BuildContext context, Future<void> Function() signOut) async {
  String text(String key) => onboardingText(context, key);
  final yes = await showDialog<bool>(
    context: context,
    builder: (dialog) => V31WorkTheme(
      child: Builder(
        builder: (dialog) => OrderDialog(
          title: text('logoutTitle'),
          body: text('logoutBody'),
          actions: [
            FilledButton(
              key: const Key('sign-out-confirm'),
              style: orderDangerStyle(ZV31.of(dialog)),
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(text('logout')),
            ),
            const SizedBox(height: 4),
            TextButton(key: const Key('sign-out-keep'), onPressed: () => Navigator.pop(dialog, false), child: Text(text('logoutKeep'))),
          ],
        ),
      ),
    ),
  );
  if (yes == true) await signOut();
}
