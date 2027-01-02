import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// Marks a form drawn as the phone frames draw it: every label stands above its 56 px field.
class PhoneForm extends InheritedWidget {
  const PhoneForm({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PhoneForm>() != null;

  @override
  bool updateShouldNotify(PhoneForm old) => false;
}

/// The typed or chosen value of a field.
TextStyle phoneValueStyle(BuildContext context) => ZV31Text.bodyStrong.copyWith(color: ZV31.of(context).ink);

const phoneFieldPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 17);

/// `V3/Input`: the label over [child], which brings no label of its own.
class PhoneLabeled extends StatelessWidget {
  const PhoneLabeled(this.label, {super.key, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Text(label, style: ZV31Text.captionStrong.copyWith(color: ZV31.of(context).inkMuted)),
      Semantics(label: label, child: child),
    ],
  );
}

/// A field that opens a picker and shows what was picked, with a clear button when [onClear] is set.
class PhonePickField extends StatelessWidget {
  const PhonePickField({super.key, required this.fieldKey, required this.label, required this.value, required this.onTap, this.onClear, this.clearLabel});
  final Key fieldKey;
  final String label, value;
  final VoidCallback? onTap, onClear;
  final String? clearLabel;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final on = onTap != null;
    return PhoneLabeled(
      label,
      child: InkWell(
        key: fieldKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(z.radiusControl),
        child: InputDecorator(
          decoration: InputDecoration(
            fillColor: on ? z.surface : z.disabledBg,
            contentPadding: phoneFieldPadding,
            suffixIcon: onClear == null ? null : IconButton(tooltip: clearLabel, icon: const Icon(Icons.close), onPressed: onClear),
          ),
          child: Text(value, style: ZV31Text.bodyStrong.copyWith(color: on ? z.ink : z.disabledInk)),
        ),
      ),
    );
  }
}
