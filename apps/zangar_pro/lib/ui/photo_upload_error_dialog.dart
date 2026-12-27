import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// Modal for one failed upload (ref 51): error icon, title, the real error
/// message, and [Повторить] / [Отмена]. Resolves to true when the user chose
/// retry, false/null otherwise. [errorKey] is the failure the section recorded;
/// the connection hint row is shown only for a real offline failure.
Future<bool?> showUploadErrorDialog(BuildContext context, String errorKey) =>
    showDialog<bool>(
      context: context,
      builder: (_) => _UploadErrorDialog(errorKey: errorKey),
    );

class _UploadErrorDialog extends StatelessWidget {
  const _UploadErrorDialog({required this.errorKey});
  final String errorKey;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Dialog(
      key: const Key('upload-error-dialog'),
      backgroundColor: z.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                key: const Key('upload-error-close'),
                tooltip: s['close'],
                onPressed: () => Navigator.pop(context, false),
                icon: const Icon(Icons.close),
              ),
            ),
            SizedBox(
              width: 72,
              height: 72,
              child: Stack(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: z.danger.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      Icons.image_outlined,
                      color: z.danger,
                      size: 36,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: z.danger,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.priority_high,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: ZSpace.md),
            Text(
              s['photoUploadFailTitle'],
              textAlign: TextAlign.center,
              style: t.titleMedium?.copyWith(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: ZSpace.xs),
            Text(
              s[errorKey],
              key: const Key('upload-error-dialog-text'),
              textAlign: TextAlign.center,
              style: t.bodyLarge?.copyWith(color: z.muted),
            ),
            if (errorKey == 'photoOffline') ...[
              const SizedBox(height: ZSpace.md),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: z.skeleton,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(Icons.wifi, color: z.ink, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s['photoNoStableConnection'],
                        style: t.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: ZSpace.md),
            FilledButton.icon(
              key: const Key('upload-error-retry'),
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.sync, size: 20),
              label: Text(s['retry']),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: z.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: ZSpace.sm),
            OutlinedButton(
              key: const Key('upload-error-cancel'),
              onPressed: () => Navigator.pop(context, false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                foregroundColor: z.ink,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(s['photoCancel']),
            ),
          ],
        ),
      ),
    );
  }
}
