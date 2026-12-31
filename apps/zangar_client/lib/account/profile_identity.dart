import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/user_profile.dart';
import '../ui/strings.dart';
import 'account_api.dart';

/// Round photo of the signed-in user; initials (or a person glyph) while there is no photo.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.name, required this.url, required this.size});
  final String? name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = (name ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
    final c = ZHomeColors.of(context);
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: c.accentSoft),
      child: initials.isEmpty
          ? Icon(Icons.person_outline_rounded, size: size * 0.5, color: c.accent)
          : Text(initials, style: zHomeText(size: size * 0.325, weight: FontWeight.w600, color: c.accent)),
    );
    final src = url;
    if (src == null) return fallback;
    return ClipOval(
      child: Image.network(src, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => fallback, frameBuilder: (_, child, frame, sync) => sync || frame != null ? child : fallback),
    );
  }
}

/// Photo or initials, the name, the phone, and the way into editing (where the photo is changed too).
class ProfileIdentity extends StatelessWidget {
  const ProfileIdentity({super.key, required this.profile, required this.onTap});
  final UserProfile profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    // [UserProfile.fullName] is an empty string, not null, when neither part is set.
    final full = profile.fullName;
    final name = full == null || full.isEmpty ? null : full;
    final phone = profile.phone;
    return MergeSemantics(child: InkWell(
      key: const Key('profile-card'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 66),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(children: [
            ProfileAvatar(name: name, url: profile.avatarUrl, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name ?? s['profileNameAdd'], key: const Key('signed-in'), maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: 16, weight: FontWeight.w600, color: c.ink, height: 22 / 16)),
                if (phone != null || name == null) ...[
                  const SizedBox(height: 2),
                  Text(phone == null ? s['profileNamePrompt'] : formatPhone(phone), key: const Key('profile-phone'), style: zHomeText(size: 13, weight: FontWeight.w400, color: c.hint, height: 18 / 13)),
                ],
              ]),
            ),
            const SizedBox(width: 12),
            Icon(Icons.chevron_right_rounded, size: 20, color: c.ink),
          ]),
        ),
      ),
    ));
  }
}
