import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// One uploaded photo of a booking as the backend lists it (metadata only; the bytes stay in private storage).
class EvidencePhoto {
  const EvidencePhoto({required this.id, required this.kindLabel, required this.sizeBytes});
  final String id;
  final String kindLabel;
  final int sizeBytes;
}

/// Read-only list of the photos of a booking. Tapping one asks for a FRESH short-lived view URL and shows the image;
/// the URL is a credential, so it is never cached, logged or kept after the dialog closes. Texts are localised by the app.
class EvidencePhotos extends StatefulWidget {
  const EvidencePhotos({
    super.key,
    required this.load,
    required this.viewUrl,
    required this.title,
    required this.emptyText,
    required this.errorText,
    required this.retryLabel,
    required this.viewFailedText,
    required this.closeLabel,
  });
  final Future<List<EvidencePhoto>> Function() load;
  final Future<String> Function(String photoId) viewUrl;
  final String title, emptyText, errorText, retryLabel, viewFailedText, closeLabel;

  @override
  State<EvidencePhotos> createState() => _EvidencePhotosState();
}

class _EvidencePhotosState extends State<EvidencePhotos> {
  late Future<List<EvidencePhoto>> _future = widget.load();

  void _retry() {
    final next = widget.load();
    setState(() {
      _future = next;
    });
  }

  Future<void> _open(EvidencePhoto p) async {
    try {
      final url = await widget.viewUrl(p.id); // fetched on every tap, never stored
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(p.kindLabel),
          content: Image.network(url, key: const Key('evidence-photo-view'), fit: BoxFit.contain, errorBuilder: (_, _, _) => Text(widget.viewFailedText)),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(widget.closeLabel))],
        ),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.viewFailedText)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Column(
      key: const Key('evidence-photos'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.title, style: t.titleMedium),
        const SizedBox(height: ZSpace.sm),
        FutureBuilder<List<EvidencePhoto>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(padding: EdgeInsets.all(ZSpace.sm), child: Center(child: CircularProgressIndicator()));
            }
            if (snap.hasError) {
              return Row(children: [
                Expanded(child: Text(widget.errorText, style: t.bodyMedium?.copyWith(color: z.danger))),
                TextButton(key: const Key('evidence-retry'), onPressed: _retry, child: Text(widget.retryLabel)),
              ]);
            }
            final list = snap.data ?? const [];
            if (list.isEmpty) return Text(widget.emptyText, key: const Key('evidence-empty'), style: t.bodyMedium?.copyWith(color: z.muted));
            return Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
              for (final p in list)
                ActionChip(
                  key: Key('evidence-${p.id}'),
                  avatar: const Icon(Icons.photo_outlined, size: 18),
                  label: Text('${p.kindLabel} · ${(p.sizeBytes / 1024).ceil()} KB'),
                  onPressed: () => _open(p),
                ),
            ]);
          },
        ),
      ],
    );
  }
}
