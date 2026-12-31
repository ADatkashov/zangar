import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/marketing_center_api.dart';
import '../../../marketing/ops/content_api.dart';
import '../../../marketing/ops/options_api.dart';
import '../../form_page.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'content_links_fields.dart';
import 'content_variant_fields.dart';
import 'ops_form.dart';
import 'ops_widgets.dart';

/// Opens the create (no [item]) or edit form. True when something was saved.
Future<bool> openContentEditor(
  BuildContext context,
  ContentApi api,
  MarketingCenterApi center,
  OptionsApi options, {
  ContentItem? item,
}) async {
  final dirty = ValueNotifier(false);
  final saved = await pushFormPage(
    context,
    ContentEditor(
      api: api,
      center: center,
      options: options,
      item: item,
      dirty: dirty,
    ),
    isDirty: () => dirty.value,
  );
  return saved == true;
}

class ContentEditor extends StatefulWidget {
  const ContentEditor({
    super.key,
    required this.api,
    required this.center,
    required this.options,
    required this.dirty,
    this.item,
  });
  final ContentApi api;
  final MarketingCenterApi center;
  final OptionsApi options;
  final ContentItem? item;
  final ValueNotifier<bool> dirty;

  @override
  State<ContentEditor> createState() => _ContentEditorState();
}

class _ContentEditorState extends State<ContentEditor> {
  late String _type = widget.item?.type ?? contentTypes.first;
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _links = ContentLinks(cities: widget.item?.cities ?? const [], services: widget.item?.services ?? const [], campaignId: widget.item?.campaignId);
  late final _variants = {for (final lang in contentLanguages) lang: VariantInputs(widget.item?.variants[lang])};

  @override
  void initState() {
    super.initState();
    for (final c in _controllers) {
      final initial = c.text;
      c.addListener(() {
        if (c.text != initial) widget.dirty.value = true;
      });
    }
  }

  Iterable<TextEditingController> get _controllers => [
    _name,
    for (final v in _variants.values) ...[v.title, v.body, v.keywords],
  ];

  @override
  void dispose() {
    _name.dispose();
    for (final v in _variants.values) {
      v.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final campaign = _links.campaignId;
    final draft = (
      name: _name.text.trim(),
      variants: {
        for (final e in _variants.entries)
          if (!e.value.isEmpty) e.key: e.value.value(_type),
      },
      cities: _links.cities,
      services: _links.services,
      campaignId: campaign == null || campaign.isEmpty ? null : campaign,
    );
    final item = widget.item;
    if (item == null) {
      await widget.api.create(_type, draft);
    } else {
      await widget.api.edit(item.id, item.version, draft);
    }
    widget.dirty.value = false;
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final item = widget.item;
    bool noLanguage() => _variants.values.every((v) => v.isEmpty);
    return OpsForm(
      title: l[item == null ? 'mct.create' : 'mct.edit'],
      submitLabel: l['mct.save'],
      submit: _save,
      children: [
        OpsNote(l[item == null ? 'mct.editorNote' : 'mct.editNote']),
        if (item == null)
          opsSelect('content-type', l['mct.type'], _type, {for (final t in contentTypes) t: codeLabel(l, 'mct.type', t)}, (v) {
            widget.dirty.value = true;
            setState(() => _type = v ?? _type);
          })
        else
          Text('${l['mct.type']}: ${codeLabel(l, 'mct.type', item.type)}'),
        opsField(
          l,
          'content-name',
          _name,
          l['mct.name'],
          required: true,
          max: maxContentName,
        ),
        ...contentLinkFields(l, _links, widget.center, widget.options, () {
          widget.dirty.value = true;
          setState(() {});
        }),
        for (final lang in contentLanguages) ...[
          const Divider(height: ZSpace.sm),
          ...variantFields(l, lang, _type, _variants[lang]!, required: lang == 'ru' ? noLanguage : null),
        ],
      ],
    );
  }
}
