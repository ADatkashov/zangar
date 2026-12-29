import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';

class ServiceDraft {
  ServiceDraft(this.categories, SalonService? s)
      : titleRu = TextEditingController(text: s?.title),
        description = TextEditingController(text: s?.description),
        price = TextEditingController(text: s == null ? '' : '${s.price}'),
        minutes = TextEditingController(text: s == null ? '60' : '${s.minutes}'),
        buffer = TextEditingController(text: '${s?.buffer ?? 0}'),
        categoryId = categories.any((c) => c.id == s?.categoryId) ? s?.categoryId : null,
        priceFrom = s?.priceFrom ?? false,
        active = s?.active ?? true;

  final List<Category> categories;
  final TextEditingController titleRu;
  final TextEditingController description;
  final TextEditingController price;
  final TextEditingController minutes;
  final TextEditingController buffer;
  final titleKk = TextEditingController();
  final titleEn = TextEditingController();
  final descriptionKk = TextEditingController();
  final descriptionEn = TextEditingController();
  String? categoryId;
  bool priceFrom;
  bool active;
  bool translationsUnknown = false;

  Map<String, Object?> toJson() {
    String? text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    return {
      'categoryId': categoryId,
      'titleRu': titleRu.text.trim(),
      'titleKk': text(titleKk),
      'titleEn': text(titleEn),
      'descriptionRu': text(description),
      'descriptionKk': text(descriptionKk),
      'descriptionEn': text(descriptionEn),
      'priceType': priceFrom ? 'from' : 'fixed',
      'priceFromTenge': int.parse(price.text.trim()),
      'durationMinutes': int.parse(minutes.text.trim()),
      'bufferMinutes': int.parse(buffer.text.trim()),
      'active': active,
    };
  }
}

class ServiceForm extends StatefulWidget {
  const ServiceForm({super.key, required this.draft, required this.save, this.photos});
  final Widget? photos;
  final ServiceDraft draft;
  final Future<void> Function(Map<String, Object?> body) save;

  @override
  State<ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<ServiceForm> {
  static const _maxPrice = 100000000;
  static const _maxMinutes = 480;
  static const _maxBuffer = 60;
  final _form = GlobalKey<FormState>();
  bool _busy = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    await widget.save(widget.draft.toJson());
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final d = widget.draft;
    Widget field(String key, String label, TextEditingController c,
            {int? max, bool number = false, int min = 0, int most = 0, bool required = false}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextFormField(
            key: Key('field-$key'),
            controller: c,
            maxLength: max,
            keyboardType: number ? TextInputType.number : null,
            decoration: InputDecoration(labelText: label, counterText: ''),
            validator: (value) {
              final text = (value ?? '').trim();
              if (number) {
                final value = int.tryParse(text);
                return value == null || value < min || value > most ? '${s['range']} $min–$most' : null;
              }
              return required && text.isEmpty ? s['required'] : null;
            },
          ),
        );
    return Form(
      key: _form,
      child: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, 12, ZSpace.md, ZSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              field('titleRu', s['titleRu'], d.titleRu, max: 120, required: true),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DropdownButtonFormField<String?>(
                  initialValue: d.categoryId,
                  decoration: InputDecoration(labelText: s['category']),
                  items: [
                    DropdownMenuItem(value: null, child: Text(s['noCategory'])),
                    for (final c in d.categories) DropdownMenuItem(value: c.id, child: Text(c.title)),
                  ],
                  onChanged: (v) => d.categoryId = v,
                ),
              ),
              field('description', s['description'], d.description, max: 500),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                      textStyle: Theme.of(context).textTheme.labelMedium, padding: const EdgeInsets.symmetric(horizontal: 4)),
                  segments: [
                    ButtonSegment(value: false, label: Text(s['fixedPrice'])),
                    ButtonSegment(value: true, label: Text(s['fromPrice'])),
                  ],
                  selected: {d.priceFrom},
                  onSelectionChanged: (v) => setState(() => d.priceFrom = v.first),
                ),
              ),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: field('price', s['priceTenge'], d.price, number: true, most: _maxPrice)),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: field('duration', s['duration'], d.minutes, number: true, min: 5, most: _maxMinutes)),
              ]),
              field('buffer', s['bufferAfter'], d.buffer, number: true, most: _maxBuffer),
              if (d.translationsUnknown) ...[BeautyNote(s['translationsLost'], warning: true), const SizedBox(height: 10)],
              ExpansionTile(
                key: const Key('translations'),
                title: Text(s['translations']),
                tilePadding: EdgeInsets.zero,
                maintainState: true,
                initiallyExpanded: d.translationsUnknown,
                childrenPadding: const EdgeInsets.only(top: ZSpace.sm),
                children: [
                  field('titleKk', s['titleKk'], d.titleKk, max: 120),
                  field('titleEn', s['titleEn'], d.titleEn, max: 120),
                  field('descKk', s['descKk'], d.descriptionKk, max: 500),
                  field('descEn', s['descEn'], d.descriptionEn, max: 500),
                ],
              ),
              ?widget.photos,
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s['visible']),
                value: d.active,
                onChanged: (v) => setState(() => d.active = v),
              ),
            ]),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(key: const Key('save-service'), onPressed: _busy ? null : _submit, child: Text(s['save'])),
            ),
          ),
        ),
      ]),
    );
  }
}
