import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_chrome.dart';
import 'strings.dart';

/// Ref 14 banner: emerald gradient card with a bell, white text and the order below it.
class DashboardNewJobBanner extends StatelessWidget {
  const DashboardNewJobBanner({
    super.key,
    required this.title,
    required this.body,
    required this.onOpen,
  });
  final String title;
  final String body;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      color: Colors.transparent,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF16C69F), Color(0xFF05A172), Color(0xFF027150)],
            stops: [0, 0.4, 1],
          ),
        ),
        child: InkWell(
          key: const Key('new-job-open'),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: [
                const Icon(
                  Icons.notifications_none_rounded,
                  color: Colors.white,
                  size: 54,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        body,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.3,
                          color: Colors.white.withValues(alpha: 0.92),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ref 13: the unavailable state - title, calendar-with-minus illustration, amber notice, «Стать доступным».
class DashboardUnavailableBlock extends StatelessWidget {
  const DashboardUnavailableBlock({
    super.key,
    required this.s,
    required this.onBecomeAvailable,
  });
  final Strings s;
  final VoidCallback onBecomeAvailable;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      key: const Key('unavailable-block'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s['unavailTitle'],
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 33,
            fontWeight: FontWeight.w800,
            color: z.ink,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          s['availableOff'],
          style: TextStyle(fontSize: 18, color: z.muted, height: 1.3),
        ),
        const SizedBox(height: 16),
        Center(child: ProCalendarIllustration(available: false, size: 240)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF3A2F1B) : const Color(0xFFFFEFD2),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.remove_circle_outline,
                size: 50,
                color: Color(0xFFE59B1F),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['unavailCardTitle'],
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        color: z.ink,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s['unavailCardBody'],
                      style: TextStyle(
                        fontSize: 17,
                        color: z.muted,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 58,
          child: FilledButton.icon(
            key: const Key('become-available'),
            onPressed: onBecomeAvailable,
            icon: const Icon(Icons.play_arrow_outlined, size: 26),
            label: Text(s['becomeAvailable']),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF047857),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}
