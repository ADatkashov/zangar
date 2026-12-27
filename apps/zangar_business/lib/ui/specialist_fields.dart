import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'biz_colors.dart';
import 'strings.dart';


/// Label above an employee-form field; required fields carry a red asterisk.
class SpecialistFieldLabel extends StatelessWidget {
  const SpecialistFieldLabel(this.text, {super.key, this.required = false});
  final String text;
  final bool required;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.xs),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text),
          if (required) const TextSpan(text: ' *', style: TextStyle(color: BizColors.danger)),
        ],
      ),
      style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

/// Prefill of a new specialist's phone (refs 48/68).
const specialistPhonePrefix = '+7 ';

/// The number as the server expects it (no spaces, dashes or brackets); null
/// when only the prefilled country code is left.
String? normalizeSpecialistPhone(String raw) {
  final value = raw.replaceAll(RegExp(r'[\s\-()]'), '');
  return value.isEmpty || value == '+7' ? null : value;
}

/// Refs 48/50/68 phone field. [locked] shows the stored number read-only with a lock (ref 50).
class SpecialistPhoneField extends StatelessWidget {
  const SpecialistPhoneField({super.key, required this.controller, this.locked = false});
  final TextEditingController controller;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return TextField(
      key: const Key('specialist-phone'),
      controller: controller,
      readOnly: locked,
      enableInteractiveSelection: !locked,
      keyboardType: TextInputType.phone,
      style: locked ? TextStyle(color: z.muted) : null,
      decoration: InputDecoration(
        filled: locked ? true : null,
        fillColor: locked ? (Theme.of(context).brightness == Brightness.dark ? BizColors.brandPanelDark : BizColors.brandSurface) : null,
        prefixIcon: Icon(Icons.phone_outlined, color: locked ? z.muted : BizColors.brand),
        suffixIcon: locked ? Icon(Icons.lock_outline, key: const Key('specialist-phone-lock'), color: z.muted, size: 20) : null,
        counterText: '',
      ),
    );
  }
}

/// Specialization (refs 48/50/68): free text, plus a drop-down of the partner
/// service categories when they load. Without categories there is no chevron.
class SpecialtyField extends StatefulWidget {
  const SpecialtyField({super.key, required this.controller, required this.categories});
  final TextEditingController controller;
  final List<ServiceCategory> categories;

  @override
  State<SpecialtyField> createState() => _SpecialtyFieldState();
}

class _SpecialtyFieldState extends State<SpecialtyField> {
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final categories = widget.categories;
    return TextField(
      key: const Key('specialist-specialty'),
      controller: widget.controller,
      maxLength: 80,
      decoration: InputDecoration(
        hintText: categories.isEmpty ? null : s['specialtyPick'],
        prefixIcon: const Icon(Icons.handyman_outlined, color: BizColors.brand),
        suffixIcon: categories.isEmpty
            ? null
            : PopupMenuButton<String>(
                key: const Key('specialist-specialty-menu'),
                tooltip: s['specialtyPick'],
                icon: const Icon(Icons.keyboard_arrow_down),
                onSelected: (title) => widget.controller.text = title,
                itemBuilder: (_) => [
                  for (final category in categories)
                    PopupMenuItem(
                      key: Key('specialty-option-${category.id}'),
                      value: category.title(s.lang),
                      child: Text(category.title(s.lang)),
                    ),
                ],
              ),
        counterText: '',
      ),
    );
  }
}
