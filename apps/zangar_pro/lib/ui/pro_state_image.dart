import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// The artwork of a V3.1 state frame (exported from its `art` layer) on the two soft circles: violet, or [warm] for the
/// failure states. Decorative.
class ProStateImage extends StatelessWidget {
  const ProStateImage(this.asset, {super.key, this.warm = false});

  const ProStateImage.jobs({super.key}) : asset = 'assets/today_empty.png', warm = false;
  const ProStateImage.lock({super.key}) : asset = 'assets/state_lock.png', warm = false;
  const ProStateImage.bell({super.key}) : asset = 'assets/state_bell.png', warm = false;
  const ProStateImage.connected({super.key}) : asset = 'assets/state_connected.png', warm = false;
  const ProStateImage.reviews({super.key}) : asset = 'assets/state_reviews.png', warm = false;
  const ProStateImage.offline({super.key}) : asset = 'assets/state_offline.png', warm = true;
  const ProStateImage.serverError({super.key}) : asset = 'assets/state_server.png', warm = true;

  final String asset;
  final bool warm;

  static Widget _circle(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );

  @override
  Widget build(BuildContext context) {
    final z = Theme.of(context).extension<ZV31>() ??
        (Theme.of(context).brightness == Brightness.dark ? ZV31.workDark : ZV31.workLight);
    final soft = warm ? z.accentSoft : z.primarySoft;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 188,
        child: Stack(
          alignment: Alignment.center,
          children: [
            _circle(188, soft.withValues(alpha: .55)),
            _circle(128, soft),
            Positioned(top: 10, child: Image.asset(asset, width: 168, height: 168)),
          ],
        ),
      ),
    );
  }
}
