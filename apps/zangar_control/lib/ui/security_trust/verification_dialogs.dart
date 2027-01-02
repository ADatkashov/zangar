import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'trust_parts.dart';
import 'trust_strings.dart';

ZStatusBadge verificationBadge(TrustStrings s, String status) => ZStatusBadge(
  kind: switch (status) {
    'SUBMITTED' => ZStatusKind.pending,
    'IN_REVIEW' => ZStatusKind.confirmed,
    'APPROVED' => ZStatusKind.success,
    'REJECTED' || 'REVOKED' => ZStatusKind.danger,
    _ => ZStatusKind.neutral,
  },
  label: s['v.$status'],
);

/// Confirmation of an approval with an optional last day of validity; null when cancelled.
Future<({DateTime? expiresAt})?> showApproveDialog(BuildContext context, String body) {
  final s = TrustStrings.of(context);
  DateTime? day;
  return showDialog<({DateTime? expiresAt})>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, refresh) => AlertDialog(
        title: Text(s['v.approve']),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(body),
              const SizedBox(height: ZSpace.md),
              Text(day == null ? s['v.noExpiry'] : '${s['v.expires']}: ${trustWhen(s, day!)}'),
              TextButton(
                key: const Key('verification-expiry'),
                onPressed: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: now.add(const Duration(days: 365)),
                    firstDate: now.add(const Duration(days: 1)),
                    lastDate: now.add(const Duration(days: 365 * 10)),
                  );
                  if (picked != null) refresh(() => day = DateTime(picked.year, picked.month, picked.day, 23, 59));
                },
                child: Text(s['v.setExpiry']),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['cancel'])),
          FilledButton(
            key: const Key('verification-approve-confirm'),
            style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48))),
            onPressed: () => Navigator.of(context).pop((expiresAt: day)),
            child: Text(s['v.approve']),
          ),
        ],
      ),
    ),
  );
}

/// Shows one private document from its short-lived link. Nothing is saved on the device by the app.
Future<void> showDocument(BuildContext context, Future<String> Function() link) async {
  final s = TrustStrings.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final String url;
  try {
    url = await link();
  } on Object catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text(trustFailure(s, e))));
    return;
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: SizedBox(
        width: 640,
        height: 480,
        child: InteractiveViewer(
          child: Image.network(url, errorBuilder: (_, _, _) => Center(child: Text(s['v.openFailed']))),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['v.close']))],
    ),
  );
}
