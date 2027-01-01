import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../ui/strings.dart';
import 'checkout_state.dart';

/// A bordered V3.1 input box.
BoxDecoration checkoutBox(ZV31 z, {bool error = false}) => BoxDecoration(
      color: z.surface,
      borderRadius: BorderRadius.circular(z.radiusControl),
      border: Border.all(color: error ? z.dangerFg : z.controlBorder),
    );

const _bare = InputDecoration(
  isCollapsed: true,
  filled: false,
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
  errorBorder: InputBorder.none,
  focusedErrorBorder: InputBorder.none,
  counterText: '',
);

/// A labelled field: the label above the box, as the V3.1 address form draws it.
class CheckoutField extends StatelessWidget {
  const CheckoutField({super.key, required this.label, required this.controller, required this.onChanged, this.fieldKey, this.hint, this.maxLength = 20});
  final String label;
  final Key? fieldKey;
  final String? hint;
  final int maxLength;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return MergeSemantics(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
        const SizedBox(height: 6),
        Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.centerLeft,
          decoration: checkoutBox(z),
          child: TextField(
            key: fieldKey,
            controller: controller,
            onChanged: onChanged,
            maxLength: maxLength,
            textCapitalization: TextCapitalization.sentences,
            style: ZV31Text.body.copyWith(color: z.ink),
            decoration: _bare.copyWith(hintText: hint, hintStyle: ZV31Text.body.copyWith(color: z.inkMuted), hintMaxLines: 2),
          ),
        ),
      ]),
    );
  }
}

/// The description box with a live "n / max" counter.
class CheckoutDescription extends StatelessWidget {
  const CheckoutDescription({super.key, required this.controller, required this.maxLength, required this.hint, required this.onChanged});
  final TextEditingController controller;
  final int maxLength;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: checkoutBox(z),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          key: const Key('checkout-description'),
          controller: controller,
          minLines: 2,
          maxLines: 6,
          maxLength: maxLength,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          onChanged: onChanged,
          style: ZV31Text.body.copyWith(color: z.ink),
          decoration: _bare.copyWith(hintText: hint, hintStyle: ZV31Text.body.copyWith(color: z.inkMuted), hintMaxLines: 2),
        ),
        const SizedBox(height: 6),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (_, v, _) => Text('${v.text.characters.length} / $maxLength', key: const Key('checkout-counter'), textAlign: TextAlign.end, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ),
      ]),
    );
  }
}

/// One picked photo: preview, remove, and the upload state (progress, failure with retry).
class CheckoutPhoto extends StatelessWidget {
  const CheckoutPhoto({super.key, required this.photo, required this.onRemove, required this.onRetry});
  final PhotoItem photo;
  final VoidCallback? onRemove;
  final VoidCallback onRetry;

  static Widget _broken(BuildContext context, Object error, StackTrace? stack) => const Center(child: Icon(Icons.broken_image_outlined));

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final p = photo;
    return ClipRRect(
      borderRadius: BorderRadius.circular(z.radiusThumb),
      child: SizedBox(
        width: 96,
        height: 96,
        child: ColoredBox(
          color: z.surfaceAlt,
          child: Stack(fit: StackFit.expand, children: [
            p.bytes != null ? Image.memory(p.bytes!, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: _broken) : Image.network(p.url!, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: _broken),
            if (p.state == PhotoState.uploading) ColoredBox(color: z.surface.withValues(alpha: 0.6), child: const Center(child: CircularProgressIndicator(strokeWidth: 3))),
            if (p.state == PhotoState.failed)
              Semantics(
                button: true,
                label: s['coRetryPhoto'],
                child: InkWell(key: const Key('photo-retry'), onTap: onRetry, child: ColoredBox(color: z.dangerBg.withValues(alpha: 0.85), child: Icon(Icons.refresh_rounded, size: 28, color: z.dangerFg))),
              ),
            Positioned(
              top: 0,
              right: 0,
              child: Semantics(
                button: true,
                label: s['coRemovePhoto'],
                child: InkResponse(
                  key: const Key('photo-remove'),
                  onTap: onRemove,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Container(
                        margin: const EdgeInsets.all(6),
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(color: z.surface, shape: BoxShape.circle),
                        child: Icon(Icons.close_rounded, size: 16, color: z.ink),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A wide "camera" / "gallery" tile.
class CheckoutPhotoSource extends StatelessWidget {
  const CheckoutPhotoSource({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusControl);
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Material(
        color: z.surfaceAlt,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: z.controlBorder)),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 96),
            child: Center(child: Padding(padding: const EdgeInsets.all(8), child: Text(label, textAlign: TextAlign.center, style: ZV31Text.subtitle.copyWith(color: onTap == null ? z.disabledInk : z.ink)))),
          ),
        ),
      ),
    );
  }
}

/// `toggle-row`: title and explanation on the left, the switch on the right; the whole row toggles.
class CheckoutToggle extends StatelessWidget {
  const CheckoutToggle({super.key, required this.title, required this.subtitle, required this.value, required this.onChanged});
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return MergeSemantics(
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                Text(subtitle, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ]),
            ),
            const SizedBox(width: 12),
            Switch(value: value, onChanged: onChanged),
          ]),
        ),
      ),
    );
  }
}

/// Inline error / hint line under a block.
class CheckoutNote extends StatelessWidget {
  const CheckoutNote(this.text, {super.key, this.error = true, this.action, this.onAction});
  final String text;
  final bool error;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [
        Expanded(child: Text(text, style: ZV31Text.caption.copyWith(color: error ? z.dangerFg : z.inkMuted))),
        if (action != null && onAction != null) TextButton(onPressed: onAction, child: Text(action!)),
      ]),
    );
  }
}

/// Warning banner ("this time is already taken").
class CheckoutBanner extends StatelessWidget {
  const CheckoutBanner({super.key, required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: z.warningBg, borderRadius: BorderRadius.circular(z.radiusControl)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.warning_amber_rounded, size: 20, color: z.warningFg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ZV31Text.captionStrong.copyWith(color: z.warningFg)),
              Text(body, style: ZV31Text.caption.copyWith(color: z.warningFg)),
            ]),
          ),
        ]),
      ),
    );
  }
}
