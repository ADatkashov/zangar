import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../shell/ref_card.dart';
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
    return RefCard(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Container(
          width: 64,
          height: 64,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(ZSpace.radius)),
          child: BeautyAvatar(imageUrl: _url, icon: Icons.storefront_outlined),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s['logo'], style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            TextButton(
              key: const Key('replace-logo'),
              onPressed: _busy ? null : _replace,
              child: Text(s[_url == null ? 'upload' : 'replace']),
            ),
          ]),
        ),
      ]),
    );
  }
}
