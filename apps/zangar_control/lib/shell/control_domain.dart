import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/control_palette.dart';
import '../ui/strings.dart';
import 'control_section.dart';

/// A business direction of the console other than Home Services (the default one). The shell knows only this
/// interface: a direction says which of the existing sections it fills and builds them itself.
abstract class ControlDomain extends ChangeNotifier {
  /// Stable id, also used in widget keys.
  String get id;

  /// Proper name shown in the direction switch.
  String get name;

  /// Whether this build and this operator have anything to see here.
  bool get available;

  bool covers(ControlSection section);

  /// Sidebar and bottom bar label of a covered section.
  String labelKey(ControlSection section) => section.labelKey;

  /// Title of the header for a covered section.
  String titleKey(ControlSection section) => labelKey(section);

  Widget body(ControlSection section, {required ValueChanged<ControlSection> go});

  /// Called after sign-in and after sign-out.
  Future<void> load();
  void reset();
}

/// The direction filter of the header (desktop) and under the app bar (phone).
class DomainSwitch extends StatelessWidget {
  const DomainSwitch({super.key, required this.domains, required this.selected, required this.onSelect, this.expand = false});

  final List<ControlDomain> domains;

  /// `null` is Home Services.
  final ControlDomain? selected;
  final ValueChanged<ControlDomain?> onSelect;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    Widget item(ControlDomain? domain, String id, String label) {
      final active = selected == domain;
      final chip = Semantics(
        button: true,
        selected: active,
        child: InkWell(
          key: Key('domain-$id'),
          borderRadius: BorderRadius.circular(ZSpace.sm),
          onTap: () => onSelect(domain),
          child: Container(
            alignment: expand ? Alignment.center : null,
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 6),
            decoration: BoxDecoration(
              color: active ? controlViolet : Colors.transparent,
              borderRadius: BorderRadius.circular(ZSpace.sm),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: active ? Theme.of(context).colorScheme.surface : z.muted,
              ),
            ),
          ),
        ),
      );
      return expand ? Expanded(child: chip) : chip;
    }

    return Container(
      key: const Key('domain-switch'),
      padding: const EdgeInsets.all(ZSpace.xs),
      decoration: BoxDecoration(
        color: z.card,
        border: Border.all(color: z.outline),
        borderRadius: BorderRadius.circular(ZSpace.radius),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          item(null, 'home', Strings.of(context)['domainHomeServices']),
          for (final d in domains) item(d, d.id, d.name),
        ],
      ),
    );
  }
}
