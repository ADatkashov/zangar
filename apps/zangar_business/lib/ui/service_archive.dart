import 'package:material_ui/material_ui.dart';

import '../services/services_api.dart';
import 'service_v31.dart';
import 'strings.dart';

/// Confirmation sheet for archiving (soft delete). Same shape as the deactivation
/// sheet; it says what is kept and that the offer can be restored.
Future<bool> confirmArchiveService(BuildContext context, OfferService offer) {
  final s = Strings.of(context);
  return confirmServiceSheet(
    context,
    title: s['svcArchiveTitle'],
    titleKey: const Key('svc-archive-title'),
    subtitle: offer.title,
    note: s['svcArchiveBody'],
    confirmLabel: s['svcArchiveConfirm'],
    confirmKey: const Key('svc-archive-confirm'),
    cancelKey: const Key('svc-archive-cancel'),
  );
}

/// Archive / restore calls with the shared feedback. Returns the updated offer or null
/// when the call failed (a snack bar was shown).
Future<OfferService?> runArchiveToggle(BuildContext context, ServicesApi api, OfferService offer) async {
  final s = Strings.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final updated = offer.archived ? await api.restore(offer.id) : await api.archive(offer.id);
    messenger.showSnackBar(SnackBar(content: Text(offer.archived ? s['svcRestoredSnack'] : s['svcArchivedSnack'])));
    return updated;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e is ServicesApiException && e.notFound ? s['svcGone'] : s['svcSaveFailed'])));
    return null;
  }
}
