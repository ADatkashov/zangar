import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import '../shell/unsaved_guard.dart';
import 'catalog/catalog_v31.dart';
import 'form_page.dart';
import 'people_v31.dart';
import 'strings.dart';

/// Opens the form: a dialog over the list (V3.1 127:251871), a page on a narrow screen. Completes `true` once saved.
Future<bool?> showCategoryForm(BuildContext context, CatalogApi api, Category? category) {
  if (MediaQuery.sizeOf(context).width < 600) return pushFormPage(context, CategoryForm(api: api, category: category));
  return showDialog<bool>(
    context: context,
    builder: (_) => UnsavedChangesGuard(
      discardResult: false,
      child: Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: CategoryForm(api: api, category: category, dialog: true),
        ),
      ),
    ),
  );
}

/// Create/edit form of one catalog category (slots 051/052): the desktop side [panel], a dialog or a full-page route.
class CategoryForm extends StatefulWidget {
  const CategoryForm({
    super.key,
    required this.api,
    this.category,
    this.panel = false,
    this.dialog = false,
    this.draft,
    this.onDraft,
    this.onSaved,
  });
  final CatalogApi api;
  final Category? category;
  final bool panel;
  final bool dialog;

  /// Unsaved input to restore, and the report of it (null once it matches the stored category).
  final Map<String, Object>? draft;
  final ValueChanged<Map<String, Object>?>? onDraft;

  /// Replaces popping the route after a save.
  final ValueChanged<Category>? onSaved;

  @override
  State<CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<CategoryForm> {
  late final _ru = TextEditingController(text: _initial('ru', widget.category?.titleRu ?? ''));
  late final _kk = TextEditingController(text: _initial('kk', widget.category?.titleKk ?? ''));
  late final _en = TextEditingController(text: _initial('en', widget.category?.titleEn ?? ''));
  late final _sort = TextEditingController(text: _initial('sort', '${widget.category?.sortOrder ?? 100}'));
  late bool _active = widget.draft?['active'] as bool? ?? widget.category?.active ?? true;
  bool _busy = false;
  bool _error = false;

  String _initial(String field, String stored) => widget.draft?[field] as String? ?? stored;

  void _changed() {
    setState(() {});
    final c = widget.category;
    final same =
        _ru.text == (c?.titleRu ?? '') &&
        _kk.text == (c?.titleKk ?? '') &&
        _en.text == (c?.titleEn ?? '') &&
        _sort.text == '${c?.sortOrder ?? 100}' &&
        _active == (c?.active ?? true);
    widget.onDraft?.call(same ? null : {'ru': _ru.text, 'kk': _kk.text, 'en': _en.text, 'sort': _sort.text, 'active': _active});
  }

  @override
  void dispose() {
    _sort.dispose();
    _ru.dispose();
    _kk.dispose();
    _en.dispose();
    super.dispose();
  }

  int? get _order {
    final value = int.tryParse(_sort.text.trim(), radix: 10);
    return value != null && value >= 0 && value <= 10000 ? value : null;
  }

  bool get _valid => _order != null && [_ru, _kk, _en].every((c) => c.text.trim().isNotEmpty && c.text.length <= 60);

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      final saved = await widget.api.saveCategory(
        id: widget.category?.id,
        titleRu: _ru.text,
        titleKk: _kk.text,
        titleEn: _en.text,
        sortOrder: _order!,
        active: _active,
      );
      if (!mounted) return;
      if (widget.onSaved == null) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _busy = false);
        widget.onSaved!(saved);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = true;
        });
      }
    }
  }

  Widget _field(Color ink, String key, TextEditingController c, String label, {String? error, TextInputType? type, int? max, String? helper}) =>
      V31Labelled(
        label,
        child: TextField(
          key: Key(key),
          controller: c,
          maxLength: max,
          keyboardType: type,
          style: ZV31Text.bodyStrong.copyWith(color: ink),
          onChanged: (_) => _changed(),
          decoration: InputDecoration(counterText: '', errorText: error, helperText: helper),
        ),
      );

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _form);

  Widget _form(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final title = widget.category == null ? s['categoryAdd'] : (widget.panel ? catText(context, 'editCategory') : s['categoryEdit']);
    final fields = <Widget>[
      Text(title, style: (widget.panel ? ZV31Text.subtitle : ZV31Text.title).copyWith(color: z.ink)),
      const SizedBox(height: 12),
      _field(z.ink, 'cat-ru', _ru, widget.panel ? catText(context, 'nameRu') : s['categoryRu'], max: 60),
      _field(z.ink, 'cat-kk', _kk, widget.panel ? catText(context, 'nameKk') : s['categoryKk'], max: 60),
      _field(z.ink, 'cat-en', _en, widget.panel ? catText(context, 'nameEn') : s['categoryEn'], max: 60),
      _field(
        z.ink,
        'cat-sort',
        _sort,
        catText(context, 'sortOrder'),
        type: TextInputType.number,
        max: null,
        helper: widget.dialog ? s['wholeNumber'] : null,
        error: _order == null ? "${s['wholeNumber']} (0–10000)" : null,
      ),
      V31Toggle(
        label: widget.panel ? catText(context, 'activeSwitch') : s['categoryShown'],
        value: _active,
        switchKey: const Key('cat-active'),
        onChanged: (v) {
          _active = v;
          _changed();
        },
      ),
      if (_error) Text(s['dirActionFailed'], key: const Key('cat-error'), style: ZV31Text.body.copyWith(color: z.dangerFg)),
    ];
    final save = FilledButton(
      key: const Key('cat-save'),
      style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
      onPressed: _valid && !_busy ? _save : null,
      child: Text(s['save']),
    );
    if (widget.panel) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: fields))),
          const SizedBox(height: 8),
          save,
        ],
      );
    }
    if (widget.dialog) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...fields,
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 12,
              runSpacing: 8,
              children: [
                TextButton(key: const Key('form-back'), onPressed: () => Navigator.of(context).maybePop(false), child: Text(s['cancel'])),
                save,
              ],
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, MediaQuery.viewInsetsOf(context).bottom + ZSpace.md),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...fields, const SizedBox(height: ZSpace.sm), save],
        ),
      ),
    );
  }
}
