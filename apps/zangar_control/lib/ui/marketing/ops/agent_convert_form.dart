import 'package:material_ui/material_ui.dart';

import '../../../marketing/ops/agents_api.dart';
import '../../../marketing/ops/content_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'content_links_fields.dart';
import 'content_variant_fields.dart';
import 'ops_form.dart';
import 'ops_widgets.dart';

/// Turns an approved agent draft into a library draft in one language; the person may correct the text.
class AgentConvertForm extends StatefulWidget {
  const AgentConvertForm({super.key, required this.ops, required this.task});
  final MarketingOps ops;
  final AgentTask task;

  @override
  State<AgentConvertForm> createState() => _AgentConvertFormState();
}

class _AgentConvertFormState extends State<AgentConvertForm> {
  String _type = contentTypes.first;
  String _language = contentLanguages.first;
  final _name = TextEditingController();
  final _links = ContentLinks();
  late final _text = VariantInputs((title: '', body: widget.task.output ?? '', keywords: null));

  @override
  void dispose() {
    _name.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() {
    final campaign = _links.campaignId;
    return widget.ops.agents.toContent(widget.task.id, _type, _language, (
      name: _name.text.trim(),
      variants: {_language: _text.value(_type)},
      cities: _links.cities,
      services: _links.services,
      campaignId: campaign == null || campaign.isEmpty ? null : campaign,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return OpsForm(
      title: l['ma.toContent'],
      submitLabel: l['ma.toContent'],
      submit: _save,
      children: [
        OpsNote(l['ma.toContentNote']),
        if (widget.task.mock) OpsNote(l['ma.mockNote']),
        opsSelect('convert-type', l['mct.type'], _type, {for (final t in contentTypes) t: codeLabel(l, 'mct.type', t)}, (v) => setState(() => _type = v ?? _type)),
        opsSelect('convert-language', l['mct.language'], _language, {for (final x in contentLanguages) x: x.toUpperCase()}, (v) => setState(() => _language = v ?? _language)),
        opsField(l, 'content-name', _name, l['mct.name'], required: true, max: maxContentName),
        // The request carries no SEO/ASO keywords; they are added when editing the library draft.
        ...variantFields(
          l,
          _language,
          _type,
          _text,
          required: () => true,
          keywords: false,
        ),
        ...contentLinkFields(
          l,
          _links,
          widget.ops.center,
          widget.ops.options,
          () => setState(() {}),
        ),
      ],
    );
  }
}
