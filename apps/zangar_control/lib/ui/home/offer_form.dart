import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../catalog/catalog_api.dart';
import '../../home/home_api.dart';
import '../../home/home_offers.dart';
import '../localization/loc.dart';
import '../marketing/marketing_format.dart' show tenge;
import 'home_list_tab.dart';
import 'home_parts.dart';
import 'publication_window.dart';
import 'service_picker.dart';
import 'trio_fields.dart';

/// Create/edit of a special offer (a real, time-limited price discount), hosted by a full-page route.
class OfferForm extends StatefulWidget {
  const OfferForm({super.key, required this.api, required this.directory, required this.probe, this.offer});
  final HomeManagementApi api;
  final HomeDirectory directory;
  final DirtyProbe probe;
  final HomeOffer? offer;

  @override
  State<OfferForm> createState() => _OfferFormState();
}

class _OfferFormState extends State<OfferForm> {
  late final HomeOfferInput? _initial = widget.offer?.input;
  late final _percent = TextEditingController(text: _initial == null ? '' : '${_initial.percent}');
  late final _subtitles = TrioText(_initial?.subtitleRu, _initial?.subtitleKk, _initial?.subtitleEn);
  late final _sort = TextEditingController(text: '${_initial?.sortOrder ?? 100}');
  late final _agreement = TextEditingController(text: _initial?.partnerAgreement);
  late String? _serviceId = _initial?.serviceId;
  late bool _active = _initial?.active ?? true;
  late DateTime? _from = _initial?.startsAt;
  late DateTime? _to = _initial?.endsAt;
  late final String _baseline = _snapshot();
  bool _busy = false;
  String? _error;

  String _snapshot() => [
    _serviceId,
    _active,
    _from,
    _to,
    _percent.text,
    _sort.text,
    _agreement.text,
    for (final c in _subtitles.controllers) c.text,
  ].join('|');

  @override
  void initState() {
    super.initState();
    _baseline; // taken before the first edit
    widget.probe.check = () => mounted && _snapshot() != _baseline;
  }

  @override
  void dispose() {
    _percent.dispose();
    _subtitles.dispose();
    _sort.dispose();
    _agreement.dispose();
    super.dispose();
  }

  CatalogService? get _service => widget.directory.services.where((s) => s.id == _serviceId).firstOrNull;
  int? get _order => int.tryParse(_sort.text.trim(), radix: 10);
  int? get _discount {
    final v = int.tryParse(_percent.text.trim(), radix: 10);
    return v != null && v >= HomeOffer.minPercent && v <= HomeOffer.maxPercent ? v : null;
  }

  bool get _periodOk => _from != null && _to != null && _to!.isAfter(_from!);
  bool get _valid =>
      _serviceId != null &&
      _discount != null &&
      _order != null &&
      _periodOk &&
      _subtitles.consistent &&
      _agreement.text.trim().isNotEmpty;

  Future<void> _pickService() async {
    final picked = await pickService(context, services: widget.directory.services, cities: widget.directory.cities);
    if (picked != null && mounted) setState(() => _serviceId = picked.id);
  }

  Future<void> _save() async {
    final l = Loc.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.saveOffer(
        HomeOfferInput(
          serviceId: _serviceId!,
          percent: _discount!,
          subtitleRu: _subtitles.ru,
          subtitleKk: _subtitles.kk,
          subtitleEn: _subtitles.en,
          active: _active,
          startsAt: _from!,
          endsAt: _to!,
          sortOrder: _order!,
          partnerAgreement: _agreement.text.trim(),
        ),
        id: widget.offer?.id,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = homeErrorText(l, e);
        });
      }
    }
  }

  void _changed() => setState(() {});

  Widget _serviceField(Loc l) {
    final service = _service;
    final offer = widget.offer;
    final title = service?.title ?? (offer != null && offer.input.serviceId == _serviceId ? offer.serviceTitle : null);
    return InkWell(
      key: const Key('home-offer-service'),
      onTap: _pickService,
      child: InputDecorator(
        decoration: InputDecoration(labelText: l['hmService'], isDense: true, suffixIcon: const Icon(Icons.search)),
        child: Text(
          title == null
              ? l['hmPickService']
              : [
                  title,
                  if (service != null) cityName(widget.directory.cities, service.city, l.lang),
                  // The amount stays on one line.
                  if (service != null) '${l['priceFromPrefix']} ${tenge(service.priceFrom)}'.replaceAll(' ', '\u00a0'),
                ].join(' · '),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final offer = widget.offer;
    const gap = SizedBox(height: ZSpace.md);
    Widget number(String key, TextEditingController c, String label, String? error) => TextField(
      key: Key(key),
      controller: c,
      keyboardType: TextInputType.number,
      onChanged: (_) => _changed(),
      decoration: InputDecoration(labelText: label, isDense: true, errorText: error, errorMaxLines: 2),
    );
    return SingleChildScrollView(
      key: const Key('home-offer-form'),
      padding: const EdgeInsets.all(ZSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l[offer == null ? 'hmCreateOffer' : 'hmEditOffer'], style: Theme.of(context).textTheme.titleLarge),
          gap,
          HomeNotice(
            '${l['hmRealDiscount']} ${l['hmFixedOnly']}',
            key: const Key('home-offer-warning'),
            icon: Icons.warning_amber_outlined,
            warning: true,
          ),
          gap,
          _serviceField(l),
          if (offer != null && offer.input.serviceId == _serviceId) ...[
            const SizedBox(height: ZSpace.xs),
            Text(
              l['hmSavedPrice']
                  .replaceAll('{base}', tenge(offer.basePrice))
                  .replaceAll('{now}', tenge(offer.discountedPrice)),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          gap,
          number('home-offer-percent', _percent, l['hmPercent'],
              _percent.text.isNotEmpty && _discount == null ? l['hmPercent'] : null),
          gap,
          TrioFields(
            keyPrefix: 'home-offer-sub',
            caption: l['hmSubtitles'],
            text: _subtitles,
            maxLength: HomeOffer.maxSubtitle,
            onChanged: _changed,
          ),
          SwitchListTile(
            key: const Key('home-offer-active'),
            contentPadding: EdgeInsets.zero,
            title: Text(l['hmActive']),
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
          PublicationWindow(
            keyPrefix: 'home-offer-window',
            required: true,
            startsAt: _from,
            endsAt: _to,
            onChanged: (from, to) => setState(() {
              _from = from;
              _to = to;
            }),
          ),
          gap,
          number('home-offer-sort', _sort, l['hmSortOrder'], _order == null ? l['wholeNumber'] : null),
          gap,
          TextField(
            key: const Key('home-offer-agreement'),
            controller: _agreement,
            maxLength: HomeOffer.maxAgreement,
            minLines: 2,
            maxLines: 5,
            onChanged: (_) => _changed(),
            decoration: InputDecoration(
              labelText: l['hmAgreementShort'],
              alignLabelWithHint: true,
              helperText: l['hmAgreement'],
              helperMaxLines: 4,
              errorText: _agreement.text.trim().isEmpty ? l['hmAgreementRequired'] : null,
            ),
          ),
          gap,
          if (_error != null) ...[
            Text(_error!, key: const Key('home-form-error'), style: TextStyle(color: ZangarColors.of(context).danger)),
            const SizedBox(height: ZSpace.sm),
          ],
          FilledButton(key: const Key('home-offer-save'), onPressed: _valid && !_busy ? _save : null, child: Text(l['hmSave'])),
        ],
      ),
    );
  }
}
