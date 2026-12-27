import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'strings.dart';

/// Confirmation sheet for archiving (soft delete). Mirrors the deactivation sheet
/// (ref 44) but says what is kept and that the offer can be restored.
Future<bool> confirmArchiveService(BuildContext context, OfferService offer) async {
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _ArchiveServiceSheet(offer: offer),
  );
  return confirmed ?? false;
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

class _ArchiveServiceSheet extends StatelessWidget {
  const _ArchiveServiceSheet({required this.offer});
  final OfferService offer;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(ZSpace.radius * 2)),
                child: Icon(Icons.inventory_2_outlined, size: 34, color: colors.primary),
              ),
            ),
            const SizedBox(height: ZSpace.md),
            Text(s['svcArchiveTitle'], key: const Key('svc-archive-title'), textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
            const SizedBox(height: ZSpace.xs),
            Text(offer.title, textAlign: TextAlign.center, style: theme.textTheme.titleSmall?.copyWith(color: colors.muted)),
            const SizedBox(height: ZSpace.sm),
            Text(s['svcArchiveBody'], textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
            const SizedBox(height: ZSpace.lg),
            FilledButton(
              key: const Key('svc-archive-confirm'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(s['svcArchiveConfirm']),
            ),
            const SizedBox(height: ZSpace.sm),
            OutlinedButton(
              key: const Key('svc-archive-cancel'),
              onPressed: () => Navigator.pop(context, false),
              child: Text(s['cancel']),
            ),
          ],
        ),
      ),
    );
  }
}
