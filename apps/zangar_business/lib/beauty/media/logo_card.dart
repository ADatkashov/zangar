import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import 'beauty_media.dart';

/// «Логотип · Заменить» (BZ-V3-169): the whole row picks a new picture. It keeps its own state, so an upload never
/// resets the profile form.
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
    return ZV31ListRow(
      key: const Key('replace-logo'),
      icon: ZV31Glyph.camera,
      title: s['logo'],
      subtitle: s[_url == null ? 'upload' : 'replace'],
      onTap: _busy ? null : _replace,
    );
  }
}
