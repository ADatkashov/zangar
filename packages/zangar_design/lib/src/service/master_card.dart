import 'package:material_ui/material_ui.dart';

import '../home/home_tokens.dart';

/// Recommended master: photo, name with the verified badge, specialty, experience and rating. Tapping opens the profile.
class ZMasterCard extends StatelessWidget {
  const ZMasterCard({
    super.key,
    required this.name,
    required this.photo,
    required this.rating,
    required this.verified,
    this.specialty,
    this.experience,
    this.verifiedLabel = 'Verified',
    this.onTap,
  });
  final String name;

  /// The server photo; without one the initial is drawn (no stock face is invented).
  final Widget? photo;
  final String? specialty;
  final String? experience;
  final Widget rating;
  final bool verified;
  final String verifiedLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final photoW = u(197), photoH = u(165);
    return Material(
      color: c.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(u(36)),
        side: BorderSide(color: c.cardBorder, width: 1.2),
      ),
      child: InkWell(
        key: const Key('master-card'),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: u(32), vertical: u(24)),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(u(20)),
                child: SizedBox(
                  width: photoW,
                  height: photoH,
                  child:
                      photo ??
                      ColoredBox(
                        color: c.accentSoft,
                        child: Center(
                          child: Text(
                            name.isEmpty ? '' : String.fromCharCode(name.runes.first).toUpperCase(),
                            style: zHomeText(size: u(56), weight: FontWeight.w800, color: c.accent),
                          ),
                        ),
                      ),
                ),
              ),
              SizedBox(width: u(26)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: u(10),
                      children: [
                        Text(
                          name,
                          style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.2),
                        ),
                        if (verified)
                          Semantics(
                            label: verifiedLabel,
                            child: Icon(Icons.verified_rounded, key: const Key('master-verified'), size: u(40), color: c.accent),
                          ),
                      ],
                    ),
                    if (specialty != null || experience != null)
                      Padding(
                        padding: EdgeInsets.only(top: u(6)),
                        child: Text(
                          [?specialty, ?experience].join(' • '),
                          style: zHomeText(size: u(26), color: c.accent, height: 1.25),
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.only(top: u(10)),
                      child: rating,
                    ),
                  ],
                ),
              ),
              SizedBox(width: u(8)),
              if (onTap != null) Icon(Icons.chevron_right_rounded, size: u(52), color: c.ink),
            ],
          ),
        ),
      ),
    );
  }
}
