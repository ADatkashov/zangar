import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

/// Called only when the user asks to add a photo again. Back cancels both
/// recovery and selection. Picking new photos explicitly discards the batch.
Future<bool?> confirmRecoveredImages(BuildContext context, List<XFile> files) async {
  final lang = Localizations.localeOf(context).languageCode;
  final labels = switch (lang) {
    'kk' => ('Алдыңғы фотоларды осы жерге тіркейсіз бе?', 'Тіркеу', 'Қайта таңдау'),
    'en' => ('Attach the previous selection here?', 'Attach', 'Choose again'),
    _ => ('Прикрепить ранее выбранные фото здесь?', 'Прикрепить', 'Выбрать заново'),
  };
  final previews = <Widget>[];
  try {
    for (final file in files) {
      if (await file.length() > 10 * 1024 * 1024) return false;
      final data = await file.readAsBytes();
      previews.add(Image.memory(data, width: 100, height: 100, fit: BoxFit.contain,
          cacheWidth: 240, errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined)));
    }
  } on Object {
    return false;
  }
  if (!context.mounted) return null;
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(labels.$1),
      content: Wrap(spacing: 8, runSpacing: 8, children: previews),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(labels.$3)),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(labels.$2)),
      ],
    ),
  );
}
