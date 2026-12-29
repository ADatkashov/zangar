import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'control_section.dart';

/// A business direction of the console other than Home Services (the default one). The shell knows only this
/// interface: a direction says which of the existing sections it fills and builds them itself.
abstract class ControlDomain extends ChangeNotifier {
  /// Stable id, also used in widget keys.
  String get id;

  /// Text key and icon of the direction switch.
  String get nameKey;
  IconData get icon;

  /// The direction's surface around the header, the switch and the pages.
  Widget surface(Widget child) => child;

  /// Bottom bar of the phone layout, in order; uncovered ones are skipped.
  List<ControlSection> get primaryMobile => ControlSection.primaryMobile;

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

/// The direction switch of Design V2: under the header on desktop and under the app bar on phones.
class DomainSwitch extends StatelessWidget {
  const DomainSwitch({super.key, required this.domains, required this.selected, required this.onSelect});

  final List<ControlDomain> domains;

  /// `null` is Home Services.
  final ControlDomain? selected;
  final ValueChanged<ControlDomain?> onSelect;

  @override
  Widget build(BuildContext context) {
    final v2 = ZHomeColors.of(context);
    final s = Strings.of(context);
    Widget item(ControlDomain? domain, String id, String labelKey, IconData icon) {
      final active = selected == domain;
      final color = active ? v2.accent : v2.hint;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          child: InkWell(
            key: Key('domain-$id'),
            borderRadius: BorderRadius.circular(ZSpace.radius),
            onTap: () => onSelect(domain),
            child: Container(
              constraints: const BoxConstraints(minHeight: 36),
              decoration: BoxDecoration(
                color: active ? v2.card : Colors.transparent,
                borderRadius: BorderRadius.circular(ZSpace.radius),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      s[labelKey],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700, color: color),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      key: const Key('domain-switch'),
      padding: const EdgeInsets.all(ZSpace.xs),
      decoration: BoxDecoration(color: v2.accentSoft, borderRadius: BorderRadius.circular(ZSpace.radiusLarge)),
      child: Row(
        children: [
          item(null, 'home', 'domainHomeServices', Icons.handyman_outlined),
          for (final d in domains) item(d, d.id, d.nameKey, d.icon),
        ],
      ),
    );
  }
}
