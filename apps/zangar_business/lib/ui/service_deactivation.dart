import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'strings.dart';

/// Confirmation sheet for hiding an active service. The action stays reversible:
/// the service can be returned to the catalog afterwards.
Future<bool> confirmDeactivateService(
  BuildContext context,
  OfferService offer,
) async {
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _DeactivateServiceSheet(offer: offer),
  );
  return confirmed ?? false;
}

class _DeactivateServiceSheet extends StatelessWidget {
  const _DeactivateServiceSheet({required this.offer});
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
                decoration: BoxDecoration(
                  // Ref 44: peach tile with an orange pause emblem.
                  color: const Color(0xFFF97316).withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(ZSpace.radius * 2),
                ),
                child: const Icon(
                  Icons.pause_circle_outline,
                  size: 34,
                  color: Color(0xFFF97316),
                ),
              ),
            ),
            const SizedBox(height: ZSpace.md),
            Text(
              s['svcDeactivateTitle'],
              key: const Key('svc-deactivate-title'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: ZSpace.xs),
            Text(
              offer.title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(color: colors.muted),
            ),
            const SizedBox(height: ZSpace.sm),
            Text(
              s['svcDeactivateBody'],
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: ZSpace.lg),
            FilledButton(
              key: const Key('svc-deactivate-confirm'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(s['svcDeactivateConfirm']),
            ),
            const SizedBox(height: ZSpace.sm),
            OutlinedButton(
              key: const Key('svc-deactivate-cancel'),
              onPressed: () => Navigator.pop(context, false),
              child: Text(s['cancel']),
            ),
          ],
        ),
      ),
    );
  }
}
