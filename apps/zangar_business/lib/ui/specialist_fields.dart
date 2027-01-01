import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'strings.dart';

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
    final z = ZV31.of(context);
    return TextField(
      key: const Key('specialist-phone'),
      controller: controller,
      readOnly: locked,
      enableInteractiveSelection: !locked,
      keyboardType: TextInputType.phone,
      style: locked ? ZV31Text.body.copyWith(color: z.inkMuted) : null,
      decoration: InputDecoration(
        fillColor: locked ? z.surfaceAlt : null,
        suffixIcon: locked ? Icon(Icons.lock_outline, key: const Key('specialist-phone-lock'), color: z.inkMuted, size: 20) : null,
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
