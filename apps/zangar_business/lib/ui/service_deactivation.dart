import 'package:material_ui/material_ui.dart';

import '../services/services_api.dart';
import 'service_v31.dart';
import 'strings.dart';

/// Confirmation sheet for hiding an active service (BZ-V3-100). The action stays reversible:
/// the service can be returned to the catalog afterwards.
Future<bool> confirmDeactivateService(BuildContext context, OfferService offer) {
  final s = Strings.of(context);
  return confirmServiceSheet(
    context,
    title: s['svcDeactivateTitle'],
    titleKey: const Key('svc-deactivate-title'),
    subtitle: s['svcDeactivateBody'],
    note: s['svcDeactivateNote'],
    confirmLabel: s['svcDeactivateConfirm'],
    confirmKey: const Key('svc-deactivate-confirm'),
    cancelKey: const Key('svc-deactivate-cancel'),
  );
}
