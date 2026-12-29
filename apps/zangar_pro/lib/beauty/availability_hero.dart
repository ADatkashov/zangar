import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/pro_palette.dart';
import 'kit.dart';
import 'strings.dart';
import 'v2.dart';
import 'workspaces.dart';

/// «Вы на линии»: the specialist's own availability switch on the V2 hero.
class AvailabilityHero extends StatefulWidget {
  const AvailabilityHero({super.key, required this.beauty, required this.me, required this.onChanged});
  final BeautyWorkspace beauty;
  final ProProfile me;
  final Future<void> Function() onChanged;

  @override
  State<AvailabilityHero> createState() => _AvailabilityHeroState();
}

class _AvailabilityHeroState extends State<AvailabilityHero> {
  bool? _pending;

  Future<void> _set(bool value) async {
    setState(() => _pending = value);
    if (await beautyRun(context, () => widget.beauty.api.setAvailable(value))) await widget.onChanged();
    if (mounted) setState(() => _pending = null);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final on = _pending ?? widget.me.available;
    final soft = Colors.white.withValues(alpha: .76);
    return BeautyHero(
      colors: on
          ? const [ProPalette.emeraldDeep, ProPalette.emerald, ProPalette.emeraldMid]
          : ZHomeColors.light.bannerGradient,
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person_outline, color: Colors.white, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(s[on ? 'online' : 'offline'], style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
                Switch(
                  key: const Key('beauty-availability'),
                  // The reference's light mint track on the gradient, in both themes.
                  activeTrackColor: ZHomeColors.light.card.withValues(alpha: .85),
                  activeThumbColor: ProPalette.emerald,
                  value: on,
                  onChanged: _pending == null ? _set : null,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(s[on ? 'ready' : 'paused'], style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('${widget.me.city} · ${widget.me.partnerName}', style: TextStyle(fontSize: 12, color: soft)),
          ],
        ),
      ),
    );
  }
}
