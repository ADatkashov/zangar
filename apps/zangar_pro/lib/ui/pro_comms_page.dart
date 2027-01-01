import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_v31.dart';

/// The frame of a pushed V3.1 screen: the back bar, a scrolling body and an optional action pinned under it.
class ProCommsPage extends StatelessWidget {
  const ProCommsPage({super.key, required this.title, required this.body, this.bottom});

  final String title;
  final Widget body;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => ProV31(
    child: Scaffold(
      body: Column(
        children: [
          ZV31AppBar.back(
            title: title,
            backLabel: MaterialLocalizations.of(context).backButtonTooltip,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(child: body),
          if (bottom case final bottom?) ProPinnedAction(child: bottom),
        ],
      ),
    ),
  );
}

/// The action pinned to the bottom edge, clear of the home indicator.
class ProPinnedAction extends StatelessWidget {
  const ProPinnedAction({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

/// The label above a field, as the frames draw it.
class ProLabeled extends StatelessWidget {
  const ProLabeled({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: ZV31Text.captionStrong.copyWith(color: ZV31.of(context).inkMuted)),
      const SizedBox(height: 6),
      child,
    ],
  );
}
