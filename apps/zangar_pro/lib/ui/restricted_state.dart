import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import 'strings.dart';
import 'support_screen.dart';

/// Reference 8: temporarily restricted specialist account (403 `account_restricted`, ADR-011).
/// Full-screen state (no shell chrome of its own): wordmark header, lock illustration, title and
/// body from the server-driven strings, a «Что делать?» card and the support CTA. Support stays
/// available for a restricted account by design (SupportService), so the button always works.
/// A secondary retry re-reads the profile in case the restriction was already lifted.
class RestrictedState extends StatelessWidget {
  const RestrictedState({super.key, required this.api, required this.onRetry});

  final JobsApi api;
  final VoidCallback onRetry;

  static const _emerald = Color(0xFF047857);
  static const _orange = Color(0xFFF59E0B);

  Future<void> _openSupport(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => SupportScreen(api: api)),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mint = dark ? const Color(0xFF123528) : const Color(0xFFDFF3EA);
    final peach = dark ? const Color(0xFF3A2C1C) : const Color(0xFFFDEBD3);
    return Container(
      key: const Key('account-restricted'),
      color: dark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFFBF6EF),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(ZSpace.lg, ZSpace.lg, ZSpace.lg, ZSpace.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const ZangarSparkleMark(size: 34, colors: [Color(0xFF34D399), Color(0xFF059669), Color(0xFF047857)]),
                        const SizedBox(width: ZSpace.sm),
                        Text(
                          'ZANGAR',
                          maxLines: 1,
                          softWrap: false,
                          style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: ZSpace.xs),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: _emerald, borderRadius: BorderRadius.circular(8)),
                          child: const Text(
                            'PRO',
                            style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.6),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Padding(
                      padding: const EdgeInsets.only(left: 42),
                      child: Text(s['forSpecialists'], style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.xl),
              Center(
                child: SizedBox(
                  width: 200,
                  height: 160,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        left: 8,
                        bottom: 0,
                        child: Container(
                          width: 150,
                          height: 140,
                          decoration: BoxDecoration(color: mint, shape: BoxShape.circle),
                        ),
                      ),
                      Container(
                        width: 118,
                        height: 104,
                        decoration: BoxDecoration(color: peach, borderRadius: BorderRadius.circular(28)),
                        child: const Icon(Icons.lock_rounded, size: 68, color: _orange),
                      ),
                      Positioned(
                        right: 6,
                        top: 2,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (width, angle) in [(16.0, -0.6), (26.0, -0.3), (18.0, 0.0)])
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Transform.rotate(
                                  angle: angle,
                                  child: Container(width: width, height: 5, decoration: BoxDecoration(color: _orange, borderRadius: BorderRadius.circular(999))),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: ZSpace.lg),
              Text(
                s['restrictedTitle'],
                textAlign: TextAlign.center,
                style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: ZSpace.md),
              Text(
                s['restrictedBody'],
                textAlign: TextAlign.center,
                style: t.bodyLarge?.copyWith(color: ZangarColors.of(context).muted),
              ),
              const SizedBox(height: ZSpace.lg),
              Container(
                padding: const EdgeInsets.all(ZSpace.md),
                decoration: BoxDecoration(color: mint, borderRadius: BorderRadius.circular(20)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, size: 30, color: dark ? const Color(0xFF34D399) : _emerald),
                    const SizedBox(width: ZSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s['restrictedHelpTitle'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: ZSpace.xs),
                          Text(s['restrictedHelpBody'], style: t.bodyMedium),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.lg),
              FilledButton.icon(
                key: const Key('account-restricted-support'),
                onPressed: () => _openSupport(context),
                icon: const Icon(Icons.chat_bubble_outline),
                label: Text(s['openSupport'], style: const TextStyle(fontWeight: FontWeight.w700)),
                style: FilledButton.styleFrom(
                  backgroundColor: _emerald,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
              const SizedBox(height: ZSpace.xs),
              TextButton(
                key: const Key('account-restricted-retry'),
                onPressed: onRetry,
                child: Text(s['retry']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
