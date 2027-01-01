import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';
import 'v31_theme.dart';

/// `V3.1/SlideActionWithAlternative` with its non-drag alternative (WCAG 2.5.7): drag the thumb to the end, or press the text
/// button and confirm. A screen reader activates the track as a plain button. Disabled while [onConfirmed] is null.
class ZV31SlideAction extends StatefulWidget {
  const ZV31SlideAction({
    super.key,
    required this.label,
    required this.tapLabel,
    required this.cancelLabel,
    required this.onConfirmed,
  });

  final String label;
  final String tapLabel;
  final String cancelLabel;
  final VoidCallback? onConfirmed;

  @override
  State<ZV31SlideAction> createState() => _ZV31SlideActionState();
}

class _ZV31SlideActionState extends State<ZV31SlideAction> {
  static const _thumb = 56.0;
  static const _inset = 4.0;

  /// Share of the free track that counts as «to the end».
  static const _threshold = 0.85;
  double _drag = 0;

  Future<void> _confirmByTap() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('slide-confirm-dialog'),
        title: Text(widget.label),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(widget.cancelLabel)),
          FilledButton(
            key: const Key('slide-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(widget.label),
          ),
        ],
      ),
    );
    if (yes == true && mounted) widget.onConfirmed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final enabled = widget.onConfirmed != null;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final free = (box.maxWidth - _thumb - _inset * 2).clamp(0.0, double.infinity);
            return Semantics(
              button: true,
              enabled: enabled,
              label: widget.label,
              onTap: enabled ? _confirmByTap : null,
              child: ExcludeSemantics(
                child: GestureDetector(
                  key: const Key('slide-action'),
                  onHorizontalDragUpdate: enabled
                      ? (d) => setState(() => _drag = (_drag + (rtl ? -d.delta.dx : d.delta.dx)).clamp(0.0, free))
                      : null,
                  onHorizontalDragEnd: enabled
                      ? (_) {
                          final reached = free > 0 && _drag >= free * _threshold;
                          setState(() => _drag = 0);
                          if (reached) widget.onConfirmed?.call();
                        }
                      : null,
                  onHorizontalDragCancel: () => setState(() => _drag = 0),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: _thumb + _inset * 2),
                    padding: const EdgeInsets.all(_inset),
                    decoration: BoxDecoration(
                      color: enabled ? z.primary : z.disabledBg,
                      borderRadius: BorderRadius.circular(z.radiusControl),
                    ),
                    child: Stack(
                      alignment: AlignmentDirectional.centerStart,
                      children: [
                        // Not positioned: large text makes the track taller instead of being cut off.
                        SizedBox(
                          width: double.infinity,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: _thumb + 4),
                            child: Text(
                              widget.label,
                              textAlign: TextAlign.center,
                              style: ZV31Text.labelLg.copyWith(color: enabled ? z.onPrimary : z.disabledInk),
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsetsDirectional.only(start: _drag),
                          child: Container(
                            key: const Key('slide-thumb'),
                            width: _thumb,
                            height: _thumb,
                            decoration: BoxDecoration(
                              color: z.surface,
                              borderRadius: BorderRadius.circular(z.radiusControl),
                            ),
                            child: Icon(Icons.arrow_forward, color: enabled ? z.primary : z.disabledInk),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        TextButton(
          key: const Key('slide-alternative'),
          onPressed: enabled ? _confirmByTap : null,
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          child: Text(widget.tapLabel, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
