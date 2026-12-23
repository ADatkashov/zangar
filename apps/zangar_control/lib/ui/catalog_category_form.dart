import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import 'strings.dart';

/// Create/edit form of one catalog category (slots 051/052), hosted by a full-page route.
class CategoryForm extends StatefulWidget {
  const CategoryForm({super.key, required this.api, this.category});
  final CatalogApi api;
  final Category? category;

  @override
  State<CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<CategoryForm> {
  late final _ru = TextEditingController(text: widget.category?.titleRu);
  late final _kk = TextEditingController(text: widget.category?.titleKk);
  late final _en = TextEditingController(text: widget.category?.titleEn);
  late final _sort = TextEditingController(text: '${widget.category?.sortOrder ?? 100}');
  late bool _active = widget.category?.active ?? true;
  bool _busy = false;
  bool _error = false;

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
      await widget.api.saveCategory(
        id: widget.category?.id,
        titleRu: _ru.text,
        titleKk: _kk.text,
        titleEn: _en.text,
        sortOrder: _order!,
        active: _active,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, MediaQuery.viewInsetsOf(context).bottom + ZSpace.md),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.category == null ? s['categoryAdd'] : s['categoryEdit'], style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: ZSpace.sm),
            TextField(key: const Key('cat-ru'), controller: _ru, maxLength: 60, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: s['categoryRu'])),
            TextField(key: const Key('cat-kk'), controller: _kk, maxLength: 60, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: s['categoryKk'])),
            TextField(key: const Key('cat-en'), controller: _en, maxLength: 60, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: s['categoryEn'])),
            TextField(key: const Key('cat-sort'), controller: _sort, keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: s['mktSort'], errorText: _order == null ? "${s['wholeNumber']} (0–10000)" : null)),
            SwitchListTile(key: const Key('cat-active'), contentPadding: EdgeInsets.zero, title: Text(s['categoryShown']), value: _active, onChanged: (v) => setState(() => _active = v)),
            if (_error) Text(s['dirActionFailed'], key: const Key('cat-error'), style: TextStyle(color: ZangarColors.of(context).danger)),
            const SizedBox(height: ZSpace.sm),
            FilledButton(key: const Key('cat-save'), onPressed: _valid && !_busy ? _save : null, child: Text(s['save'])),
          ],
        ),
      ),
    );
  }
}
