import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import 'beauty_media.dart';

/// The salon logo with its replace button. It keeps its own picture, so an upload never resets the profile form.
class LogoCard extends StatefulWidget {
  const LogoCard({super.key, required this.api, required this.media, required this.salon});
  final BeautyApi api;
  final BeautyMedia media;
  final Salon salon;

  @override
  State<LogoCard> createState() => _LogoCardState();
}

class _LogoCardState extends State<LogoCard> {
  late String? _url = widget.salon.logoUrl;
  bool _busy = false;

  Future<void> _replace() async {
    setState(() => _busy = true);
    if (await widget.media.addImage(context, widget.api, const ImageTarget.logo())) {
      try {
        _url = (await widget.api.salon()).logoUrl;
      } on BeautyException catch (e) {
        if (mounted) showBeautyError(context, e);
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    return Row(children: [
      Container(
        width: 56,
        height: 56,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
        child: BizAvatar(imageUrl: _url, icon: Icons.storefront_outlined),
      ),
      const SizedBox(width: 12),
      Expanded(child: Text(s['logo'], style: ZV31Text.subtitle.copyWith(color: z.ink))),
      TextButton(
        key: const Key('replace-logo'),
        onPressed: _busy ? null : _replace,
        child: Text(s[_url == null ? 'upload' : 'replace']),
      ),
    ]);
  }
}
