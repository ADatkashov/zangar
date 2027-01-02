import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_navigation.dart';
import 'strings.dart';

/// The open order was taken off this specialist: its actions are gone, the way back stays.
class JobGoneView extends StatelessWidget {
  const JobGoneView({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    return Scaffold(
      key: const Key('job-gone'),
      appBar: proV31BackAppBar(context, s['orderWord']),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(ZSpace.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // The mockup's drawing is not an approved asset: a plain icon stands in.
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(color: z.neutral.bg, shape: BoxShape.circle),
                child: Icon(Icons.assignment_late_outlined, size: 56, color: z.primary),
              ),
              const SizedBox(height: ZSpace.lg),
              Text(
                s['jobGoneTitle'],
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: z.ink),
              ),
              const SizedBox(height: ZSpace.sm),
              Text(s['jobGoneBody'], textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: z.muted)),
              const SizedBox(height: ZSpace.lg),
              FilledButton(
                key: const Key('job-gone-back'),
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(minimumSize: const Size(220, 48)),
                child: Text(s['jobGoneBack']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
