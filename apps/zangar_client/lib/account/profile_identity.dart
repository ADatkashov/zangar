import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/user_profile.dart';
import '../ui/strings.dart';
import 'account_api.dart';
import 'account_widgets.dart';

/// Round photo of the signed-in user; initials (or a person glyph) while there is no photo.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.name, required this.url, required this.size});
  final String? name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = (name ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF8B6CFF), Color(0xFF4A22E0)])),
      child: initials.isEmpty
          ? Icon(Icons.person_rounded, size: size * 0.5, color: Colors.white)
          : Text(initials, style: zHomeText(size: size * 0.36, weight: FontWeight.w800, color: Colors.white)),
    );
    final src = url;
    if (src == null) return fallback;
    return ClipOval(
      child: Image.network(src, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => fallback, frameBuilder: (_, child, frame, sync) => sync || frame != null ? child : fallback),
    );
  }
}

/// Photo, "First L." with the verified mark, phone and the way into editing.
class ProfileIdentity extends StatelessWidget {
  const ProfileIdentity({super.key, required this.profile, required this.onTap, required this.onPhoto});
  final UserProfile profile;
  final VoidCallback onTap;
  final VoidCallback onPhoto;

  /// "Арсылан Д.": the surname shortened to its initial, as on the reference.
  static String? shortName(String? first, String? last) {
    if (first == null || first.isEmpty) return last == null || last.isEmpty ? null : last;
    return last == null || last.isEmpty ? first : '$first ${String.fromCharCode(last.runes.first).toUpperCase()}.';
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    double p(double v) => accountPx(context, v);
    final name = shortName(profile.displayName, profile.surname);
    final phone = profile.phone;
    return InkWell(
      key: const Key('profile-card'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(p(32)),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: p(14)),
        child: Row(children: [
          Semantics(
            button: true,
            label: s['accPhotoChange'],
            child: GestureDetector(key: const Key('profile-photo'), behavior: HitTestBehavior.opaque, onTap: onPhoto, child: Stack(clipBehavior: Clip.none, children: [
            ProfileAvatar(name: profile.fullName, url: profile.avatarUrl, size: p(174)),
            Positioned(
              right: -p(2),
              bottom: p(2),
              child: Container(
                width: p(52),
                height: p(52),
                decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle, border: Border.all(color: c.card, width: 2)),
                child: Icon(Icons.edit_outlined, size: p(28), color: Colors.white),
              ),
            ),
          ])),
          ),
          SizedBox(width: p(31)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(name ?? s['profileNameAdd'], key: const Key('signed-in'), maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: p(40), weight: FontWeight.w800, color: c.ink, height: 1.2))),
                if (phone != null) ...[
                  SizedBox(width: p(14)),
                  Icon(Icons.verified_rounded, key: const Key('profile-verified'), size: p(42), color: c.accent, semanticLabel: s['accPhoneVerified']),
                ],
              ]),
              if (phone != null || name == null) ...[
                SizedBox(height: p(10)),
                Text(phone == null ? s['profileNamePrompt'] : formatPhone(phone), key: const Key('profile-phone'), style: zHomeText(size: p(31), weight: FontWeight.w500, color: c.ink, height: 1.25)),
              ],
            ]),
          ),
          Icon(Icons.chevron_right_rounded, size: p(52), color: c.ink),
        ]),
      ),
    );
  }
}
