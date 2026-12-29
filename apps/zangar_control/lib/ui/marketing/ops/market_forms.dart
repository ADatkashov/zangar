import 'package:material_ui/material_ui.dart';

import '../../../marketing/ops/market_api.dart';
import '../../../marketing/ops/partner_leads_api.dart' show leadDirections;
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'ops_form.dart';

String? _url(Loc l, String v) {
  final u = Uri.tryParse(v);
  return u != null && (u.scheme == 'https' || u.scheme == 'http') && u.host.isNotEmpty ? null : l['mo.mi.urlInvalid'];
}

Map<String, Object> _filled(Map<String, String> values) => {
  for (final e in values.entries)
    if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
};

/// `POST /market/competitors`.
class CompetitorForm extends StatefulWidget {
  const CompetitorForm({super.key, required this.api});
  final MarketApi api;

  @override
  State<CompetitorForm> createState() => _CompetitorFormState();
}

class _CompetitorFormState extends State<CompetitorForm> {
  final _name = TextEditingController();
  final _site = TextEditingController();
  final _note = TextEditingController();
  String _direction = '';

  @override
  void dispose() {
    _name.dispose();
    _site.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return OpsForm(
      title: l['mo.mi.addCompetitor'],
      submitLabel: l['mo.save'],
      submit: () => widget.api.createCompetitor(_filled({'name': _name.text, 'direction': _direction, 'websiteUrl': _site.text, 'note': _note.text})),
      children: [
        opsField(l, 'comp-name', _name, l['mo.name'], required: true, max: 120),
        opsSelect('comp-direction', l['mo.direction'], '', {for (final d in leadDirections) d: l['mo.dir.$d']}, (v) => _direction = v ?? '', noneLabel: l['mo.none']),
        opsField(l, 'comp-site', _site, l['mo.mi.website'], max: 500, keyboard: TextInputType.url, check: (v) => _url(l, v)),
        opsField(l, 'comp-note', _note, l['mo.note'], max: 500, lines: 3),
      ],
    );
  }
}

/// `POST /market/observations`. A confirmed fact needs a source URL and a retrieval date and is entered by a person.
class ObservationForm extends StatefulWidget {
  const ObservationForm({super.key, required this.api});
  final MarketApi api;

  @override
  State<ObservationForm> createState() => _ObservationFormState();
}

class _ObservationFormState extends State<ObservationForm> {
  String _kind = 'assumption';
  String _category = observationCategories.first;
  String _competitor = '';
  bool _ai = false;
  Map<String, String> _competitors = const {};
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _source = TextEditingController();
  final _date = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadCompetitors();
  }

  Future<void> _loadCompetitors() async {
    try {
      final items = await widget.api.competitors();
      if (mounted) setState(() => _competitors = {for (final c in items) c.id: c.name});
    } catch (_) {
      // The competitor is optional; the form stays usable without the list.
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _body, _source, _date]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _fact => _kind == 'confirmed_fact';

  /// A confirmed fact is never an opportunity or a recommendation.
  bool _allowed(String category) => !_fact || (category != 'opportunity' && category != 'recommendation');

  Map<String, Object> _fields() => _filled({
    'kind': _kind,
    'category': _category,
    'competitorId': _competitor,
    'origin': _ai && !_fact ? 'ai' : 'manual',
    'title': _title.text,
    'body': _body.text,
    'sourceUrl': _source.text,
    'retrievedOn': _date.text,
  });

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return OpsForm(
      title: l['mo.mi.addObservation'],
      submitLabel: l['mo.save'],
      submit: () => widget.api.createObservation(_fields()),
      children: [
        opsSelect('obs-kind', l['mo.mi.kind'], _kind, {for (final k in observationKinds) k: l['mo.kind.$k']}, (v) => setState(() {
          _kind = v!;
          if (!_allowed(_category)) _category = 'market_fact';
        })),
        KeyedSubtree(
          key: ValueKey(_kind),
          child: opsSelect('obs-category', l['mo.mi.category'], _category, {
            for (final c in observationCategories)
              if (_allowed(c)) c: codeLabel(l, 'mo.cat', c),
          }, (v) => _category = v!),
        ),
        KeyedSubtree(
          key: ValueKey(_competitors.length),
          child: opsSelect('obs-competitor', l['mo.mi.competitor'], _competitor, _competitors, (v) => _competitor = v ?? '', noneLabel: l['mo.none']),
        ),
        opsField(l, 'obs-title', _title, l['mo.mi.title'], required: true, max: 160),
        opsField(l, 'obs-body', _body, l['mo.mi.body'], required: true, max: 2000, lines: 4),
        opsField(l, 'obs-source', _source, l['mo.mi.source'], required: _fact, max: 500, keyboard: TextInputType.url, check: (v) => _url(l, v)),
        opsField(l, 'obs-date', _date, l['mo.mi.retrievedIso'], required: _fact, check: (v) => isIsoDate(v) ? null : l['mo.dateInvalid']),
        if (!_fact) SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(l['mo.mi.ai']), value: _ai, onChanged: (v) => setState(() => _ai = v)),
      ],
    );
  }
}
