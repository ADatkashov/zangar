import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/v31_work_theme.dart';

/// V3.1 page of the registration and application-status screens (127:140491 … 127:140587).
///
/// With a [header] it is a registration step: app bar, stage bar, headline and a fixed bottom zone. Without one it
/// is a status page: content and the bottom zone, [centered] vertically when the frame draws it so.
class OnboardingFrame extends StatelessWidget {
  const OnboardingFrame({
    super.key,
    required this.title,
    this.subtitle,
    this.header,
    this.onBack,
    this.swallowBack = false,
    this.leadingLabel,
    this.onLeading,
    this.stage,
    this.stageCaption,
    this.gap = 12,
    this.busy = false,
    this.centered = false,
    this.footer,
    required this.children,
  });

  /// The headline; null when the content draws its own.
  final String? title;
  final String? subtitle;
  final String? header;

  /// One step back; also what system Back does.
  final VoidCallback? onBack;

  /// Non-root step that is temporarily busy: system Back is ignored instead of leaving the app.
  final bool swallowBack;

  /// The app-bar arrow of the first step, which has no previous step. System Back is not affected.
  final String? leadingLabel;
  final VoidCallback? onLeading;
  final int? stage;
  final String? stageCaption;
  final double gap;
  final bool busy;
  final bool centered;
  final Widget? footer;
  final List<Widget> children;

  static const steps = 4;

  Widget _content(ZV31 z) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (stage != null) ...[
        ZV31StageBar(stage: stage!, total: steps, caption: stageCaption ?? ''),
        SizedBox(height: gap),
      ],
      if (title != null)
        Semantics(
          header: true,
          child: Text(title!, style: ZV31Text.headline.copyWith(color: z.ink)),
        ),
      if (subtitle != null) ...[
        SizedBox(height: gap),
        Text(subtitle!, style: ZV31Text.body.copyWith(color: z.inkMuted)),
      ],
      if (title != null) SizedBox(height: gap),
      ...children,
    ],
  );

  Widget _page(BuildContext context) {
    final z = ZV31.of(context);
    final back = onBack ?? onLeading;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: LayoutBuilder(
              builder: (context, page) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (header != null)
                    back == null && !swallowBack
                        ? ZV31AppBar.root(title: header!)
                        : ZV31AppBar.back(
                            title: header!,
                            backLabel: leadingLabel ?? MaterialLocalizations.of(context).backButtonTooltip,
                            // While a step is busy the arrow waits, as system Back does.
                            onBack: back ?? () {},
                          ),
                  if (busy) const LinearProgressIndicator(),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, space) => SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                        child: centered
                            ? ConstrainedBox(
                                constraints: BoxConstraints(minHeight: (space.maxHeight - 24).clamp(0, double.infinity)),
                                child: Center(child: _content(z)),
                              )
                            : _content(z),
                      ),
                    ),
                  ),
                  if (footer != null)
                    // Large text or a short screen: the bottom zone scrolls instead of pushing the page away.
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: page.maxHeight * 0.6),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                        child: footer,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => V31WorkTheme(
    // System Back / gesture mirrors the in-app arrow: steps go back one step, only the first screen may leave the app.
    child: PopScope(
      canPop: onBack == null && !swallowBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack?.call();
      },
      child: Builder(builder: _page),
    ),
  );
}

/// The bottom zone of a registration step: a failed request, the consent of the first step, and the next action.
class RegistrationFooter extends StatelessWidget {
  const RegistrationFooter({
    super.key,
    required this.error,
    required this.consent,
    required this.label,
    required this.blocked,
    required this.onNext,
  });
  final String? error;
  final List<Widget> consent;
  final String label;
  final bool blocked;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      if (error != null) Semantics(liveRegion: true, child: ZV31Banner(text: error!, tone: ZV31Tone.danger)),
      ...consent,
      ZV31Button(label: label, onPressed: blocked ? null : onNext),
    ],
  );
}
