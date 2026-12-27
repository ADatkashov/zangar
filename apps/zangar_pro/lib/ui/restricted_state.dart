import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import 'pro_account_page.dart';
import 'strings.dart';
import 'support_screen.dart';
import 'pro_palette.dart';

/// Reference 8: temporarily restricted specialist account (403 `account_restricted`, ADR-011).
/// Full-screen state (no shell chrome of its own): wordmark header, lock illustration, title and
/// body from the server-driven strings, a «Что делать?» card and the support CTA. Support stays
/// available for a restricted account by design (SupportService), so the button always works.
/// A secondary retry re-reads the profile in case the restriction was already lifted.
class RestrictedState extends StatelessWidget {
  const RestrictedState({super.key, required this.api, required this.onRetry});

  final JobsApi api;
  final VoidCallback onRetry;

  static const _emerald = ProPalette.emerald;
  static const _orange = ProPalette.amber;

  Future<void> _openSupport(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => SupportScreen(api: api)),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mint = dark ? const Color(0xFF123528) : const Color(0xFFDFF3EA);
    final peach = dark ? const Color(0xFF3A2C1C) : const Color(0xFFFDEBD3);
    return ProAccountPage(
      key: const Key('account-restricted'),
      header: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ZangarSparkleMark(size: 40, colors: [ProPalette.emeraldMint, ProPalette.emeraldMid, ProPalette.emerald]),
              const SizedBox(width: ZSpace.sm),
              Text(
                'ZANGAR',
                maxLines: 1,
                softWrap: false,
                textScaler: TextScaler.noScaling,
                style: TextStyle(fontFamily: 'Manrope', fontSize: 28, fontWeight: FontWeight.w800, color: z.ink),
              ),
              const SizedBox(width: ZSpace.xs),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: _emerald, borderRadius: BorderRadius.circular(8)),
                child: const Text(
                  'PRO',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 0.6),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 50),
            child: Text(s['forSpecialists'], textScaler: TextScaler.noScaling, style: t.bodyMedium?.copyWith(fontSize: 16, color: z.muted)),
          ),
        ],
      ),
      illustration: SizedBox(
        width: 250,
        height: 190,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              left: 12,
              bottom: 4,
              child: Container(width: 200, height: 180, decoration: BoxDecoration(color: mint, shape: BoxShape.circle)),
            ),
            Container(
              width: 150,
              height: 134,
              decoration: BoxDecoration(color: peach, borderRadius: BorderRadius.circular(34)),
              child: const Icon(Icons.lock_rounded, size: 90, color: _orange),
            ),
            Positioned(
              right: 14,
              top: 4,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (width, angle) in [(18.0, -0.6), (30.0, -0.3), (20.0, 0.0)])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Transform.rotate(
                        angle: angle,
                        child: Container(width: width, height: 6, decoration: BoxDecoration(color: _orange, borderRadius: BorderRadius.circular(999))),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      title: s['restrictedTitle'],
      body: s['restrictedBody'],
      extras: [
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          decoration: BoxDecoration(color: mint, borderRadius: BorderRadius.circular(18)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 34, color: dark ? ProPalette.emeraldMint : _emerald),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s['restrictedHelpTitle'], style: t.titleMedium?.copyWith(fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(s['restrictedHelpBody'], style: t.bodyMedium?.copyWith(fontSize: 17, height: 1.25)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
      bottom: [
        FilledButton.icon(
          key: const Key('account-restricted-support'),
          onPressed: () => _openSupport(context),
          icon: const Icon(Icons.chat_bubble_outline, size: 28),
          label: Text(s['openSupport'], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          style: FilledButton.styleFrom(
            backgroundColor: _emerald,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(64),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        // Not in the mock: re-reads the profile in case the restriction was already lifted.
        TextButton(
          key: const Key('account-restricted-retry'),
          onPressed: onRetry,
          child: Text(s['retry']),
        ),
      ],
    );
  }
}
