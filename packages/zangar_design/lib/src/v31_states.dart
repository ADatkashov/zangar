import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';
import 'v31_components.dart';
import 'v31_icons.dart';
import 'v31_theme.dart';

// V3.1 screen states, dialog, bottom sheet and stage bar (design not accepted). Use them under `zangarV31Theme`.

/// Buttons in states and dialogs are the 48 px size.
const _buttonSize = Size(48, 48);

enum _StateKind { empty, error, offline, noAccess }

/// `V3/State/Empty|Error|Offline|NoAccess`: a centred explanation with at most one button. Empty offers the primary
/// action; error and offline offer a retry; no access offers nothing.
class ZV31State extends StatelessWidget {
  const ZV31State.empty({super.key, required this.title, this.body, this.action, this.onAction, this.glyph})
    : _kind = _StateKind.empty;

  const ZV31State.error({super.key, required this.title, this.body, this.action, this.onAction, this.glyph})
    : _kind = _StateKind.error;

  const ZV31State.offline({super.key, required this.title, this.body, this.action, this.onAction, this.glyph})
    : _kind = _StateKind.offline;

  const ZV31State.noAccess({super.key, required this.title, this.body, this.glyph})
    : _kind = _StateKind.noAccess,
      action = null,
      onAction = null;

  final _StateKind _kind;
  final String title;
  final String? body;
  final String? action;
  final VoidCallback? onAction;

  /// Replaces the icon of the state.
  final ZV31Glyph? glyph;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final error = _kind == _StateKind.error;
    final icon =
        glyph ??
        switch (_kind) {
          _StateKind.empty => ZV31Glyph.inbox,
          _StateKind.error => ZV31Glyph.alert,
          _StateKind.offline => ZV31Glyph.wifiOff,
          _StateKind.noAccess => ZV31Glyph.lock,
        };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Container(
            width: 88,
            height: 88,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: error ? z.dangerBg : z.primarySoft, shape: BoxShape.circle),
            child: ZV31Icon(icon, size: 40, color: error ? z.dangerFg : z.primary),
          ),
          Semantics(
            header: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: ZV31Text.section.copyWith(color: z.ink),
            ),
          ),
          if (body != null)
            Text(
              body!,
              textAlign: TextAlign.center,
              style: ZV31Text.body.copyWith(color: z.inkMuted),
            ),
          if (action != null)
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 220),
              child: _kind == _StateKind.empty
                  ? FilledButton(
                      onPressed: onAction,
                      style: FilledButton.styleFrom(minimumSize: _buttonSize),
                      child: Text(action!, textAlign: TextAlign.center),
                    )
                  : OutlinedButton(
                      onPressed: onAction,
                      style: OutlinedButton.styleFrom(minimumSize: _buttonSize),
                      child: Text(action!, textAlign: TextAlign.center),
                    ),
            ),
        ],
      ),
    );
  }
}

/// `V3/State/Loading`: a still skeleton for a page load (no spinner). [label] is announced instead of the blocks.
class ZV31Skeleton extends StatelessWidget {
  const ZV31Skeleton({super.key, required this.label, this.hero = true, this.rows = 3});

  final String label;

  /// The large block on top.
  final bool hero;
  final int rows;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    Widget block(double width, double height, double radius) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(radius)),
    );
    return Semantics(
      label: label,
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          if (hero) block(double.infinity, 132, z.radiusControl),
          for (var i = 0; i < rows; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                spacing: 12,
                children: [
                  block(56, 56, z.radiusThumb),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [block(200, 14, z.radiusTag), block(130, 12, z.radiusTag)],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// `V3/StageBar`: thin job progress, [stage] of [total] segments filled, with [caption] under it.
class ZV31StageBar extends StatelessWidget {
  const ZV31StageBar({super.key, required this.stage, required this.caption, this.total = 5})
    : assert(total > 0 && stage >= 0 && stage <= total);

  final int stage;
  final int total;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        ExcludeSemantics(
          child: Row(
            spacing: 4,
            children: [
              for (var i = 0; i < total; i++)
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: ShapeDecoration(
                      color: i < stage ? z.primary : z.disabledBg,
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Text(caption, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
      ],
    );
  }
}

/// `V3/Dialog`, only for consequential actions: the action over a text button that goes back. A [destructive] action
/// is tinted with the danger colours.
class ZV31Dialog extends StatelessWidget {
  const ZV31Dialog({
    super.key,
    required this.title,
    required this.body,
    required this.action,
    required this.back,
    required this.onAction,
    required this.onBack,
    this.destructive = false,
  });

  final String title;
  final String body;
  final String action;
  final String back;
  final VoidCallback onAction;
  final VoidCallback onBack;
  final bool destructive;

  /// Shows the dialog; true when the action was chosen.
  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String body,
    required String action,
    required String back,
    bool destructive = false,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => ZV31Dialog(
          title: title,
          body: body,
          action: action,
          back: back,
          destructive: destructive,
          onAction: () => Navigator.of(context).pop(true),
          onBack: () => Navigator.of(context).pop(false),
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: ZV31Text.title.copyWith(color: z.ink)),
            ),
            Text(body, style: ZV31Text.body.copyWith(color: z.inkMuted)),
            const SizedBox.shrink(),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                minimumSize: _buttonSize,
                backgroundColor: destructive ? z.dangerBg : null,
                foregroundColor: destructive ? z.dangerFg : null,
              ),
              child: Text(action, textAlign: TextAlign.center),
            ),
            TextButton(
              onPressed: onBack,
              child: Text(back, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}

/// `V3/SheetHeader`: the top of every bottom sheet: handle, title, optional subtitle and a close button.
class ZV31SheetHeader extends StatelessWidget {
  const ZV31SheetHeader({super.key, required this.title, required this.closeLabel, this.subtitle, this.onClose});

  final String title;
  final String? subtitle;
  final String closeLabel;

  /// Defaults to popping the route.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Container(
          width: 40,
          height: 4,
          decoration: ShapeDecoration(color: z.controlBorder, shape: const StadiumBorder()),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(title, style: ZV31Text.title.copyWith(color: z.ink)),
                    ),
                    if (subtitle != null) Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                  ],
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(color: z.surfaceAlt, shape: BoxShape.circle),
              child: ZV31IconButton(
                glyph: ZV31Glyph.close,
                label: closeLabel,
                onPressed: onClose ?? () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Shows a V3.1 bottom sheet: [header], then [children], scrolling, above the keyboard and the home indicator.
Future<T?> showZV31Sheet<T>(
  BuildContext context, {
  required ZV31SheetHeader header,
  required List<Widget> Function(BuildContext) children,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: false,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [header, ...children(context)],
        ),
      ),
    ),
  ),
);
