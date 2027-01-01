import 'package:material_ui/material_ui.dart';

import '../flags/flags_screen.dart';
import '../flags/platform_flags.dart';
import '../registry/shard_registry_api.dart';
import '../ui/infrastructure/database_infrastructure_screen.dart';
import 'control_section.dart';

/// Flags and the shard registry: the same screens in every direction. On a wide screen they share one page
/// (V3.1 127:247516); narrower, each keeps its own.
class PlatformPage extends StatelessWidget {
  const PlatformPage({super.key, required this.section, required this.flags, required this.registry, required this.canChange});

  final ControlSection section;
  final PlatformFlags? flags;

  /// Null when the registry is not wired or the operator may not see it.
  final ShardRegistryApi? registry;
  final bool canChange;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final flags = this.flags;
      final registry = this.registry;
      final both = box.maxWidth >= DatabaseInfrastructureScreen.sideFrom && registry != null && (flags?.available ?? false);
      if (section == ControlSection.flags && !both) {
        return flags == null ? const SizedBox.shrink() : FlagsScreen(flags: flags, canChange: canChange);
      }
      if (registry == null) return const SizedBox.shrink();
      return DatabaseInfrastructureScreen(
        key: const Key('section-infrastructure'),
        api: registry,
        side: both ? FlagsScreen(flags: flags!, canChange: canChange, cardOnly: true) : null,
      );
    },
  );
}
