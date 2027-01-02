import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../booking/booking_transport.dart';
import '../home/home_http.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDayShort;
import '../ui/unsaved_guard.dart';

/// A restriction of the customer's account as the person sees it: the operator's note, never the internal reason.
class Restriction {
  const Restriction({required this.id, this.note, this.expiresAt, this.appealStatus, this.decision, this.canAppeal = false});
  final String id;
  final String? note;
  final DateTime? expiresAt;

  /// Null while no appeal was filed, then `pending`, `accepted` or `rejected`.
  final String? appealStatus;
  final String? decision;
  final bool canAppeal;
}

/// Home Services `/me/restrictions`.
abstract interface class RestrictionsApi {
  /// The restrictions in force on the customer side.
  Future<List<Restriction>> restrictions();
  Future<void> appeal(String id, String message);
}

/// Null for a backend without it.
RestrictionsApi? restrictionsApi(Object api) => switch (api) {
      RestrictionsApi own => own,
      HomeDelegate backend => HttpRestrictions(backend.homeHttp.transport),
      _ => null,
    };

class HttpRestrictions implements RestrictionsApi {
  const HttpRestrictions(this.transport);
  final BookingTransport transport;

  @override
  Future<List<Restriction>> restrictions() async {
    final list = await transport.json(() => transport.get(transport.uri('/api/v1/me/restrictions'))) as List<dynamic>;
    final now = DateTime.now();
    return [
      for (final j in list.cast<Map<String, dynamic>>())
        if (j['subjectType'] == 'client' && j['liftedAt'] == null && (DateTime.tryParse(j['expiresAt'] as String? ?? '')?.isAfter(now) ?? true))
          Restriction(
            id: j['id'] as String,
            note: j['partyNote'] as String?,
            expiresAt: DateTime.tryParse(j['expiresAt'] as String? ?? ''),
            appealStatus: (j['appeal'] as Map<String, dynamic>?)?['status'] as String?,
            decision: (j['appeal'] as Map<String, dynamic>?)?['decisionReason'] as String?,
            canAppeal: j['canAppeal'] == true,
          ),
    ];
  }

  @override
  Future<void> appeal(String id, String message) async {
    await transport.json(
      () => http.Request('POST', transport.uri('/api/v1/me/restrictions/$id/appeal'))
        ..headers.addAll(BookingTransport.jsonHeaders)
        ..body = jsonEncode({'message': message}),
    );
  }
}

/// The restriction cards of the support hub. Nothing is drawn while there is none or the list cannot be read.
class RestrictionSection extends StatefulWidget {
  const RestrictionSection({super.key, required this.api});
  final RestrictionsApi api;

  @override
  State<RestrictionSection> createState() => _RestrictionSectionState();
}

class _RestrictionSectionState extends State<RestrictionSection> {
  List<Restriction> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.api.restrictions();
      if (mounted) setState(() => _items = items);
    } on Object {
      // The next visit asks again.
    }
  }

  Future<void> _appeal(Restriction r) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AppealScreen(api: widget.api, id: r.id)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        final z = ZV31.of(context);
        final body = ZV31Text.body.copyWith(color: z.ink);
        return Column(children: [
          for (final r in _items)
            Card(
              key: Key('restriction-${r.id}'),
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s['restrictOrders'], style: ZV31Text.subtitle.copyWith(color: z.dangerFg)),
                    if (r.note != null) Text(r.note!, style: body),
                    if (r.expiresAt case final until?) Text(s['restrictUntil'].replaceAll('{date}', formatDayShort(s.lang, until.toLocal())), style: body),
                    if (r.appealStatus == 'pending') Text(s['restrictPending'], style: body),
                    if (r.appealStatus == 'rejected') Text([s['restrictRejected'], ?r.decision].join(' · '), style: body),
                    if (r.canAppeal) TextButton(key: Key('restriction-appeal-${r.id}'), onPressed: () => _appeal(r), child: Text(s['restrictAppeal'])),
                  ]),
                ),
              ),
            ),
        ]);
      });
}

/// The text of an appeal. A repeat or an ended restriction is told as such by the list it returns to.
class AppealScreen extends StatefulWidget {
  const AppealScreen({super.key, required this.api, required this.id});
  final RestrictionsApi api;
  final String id;

  @override
  State<AppealScreen> createState() => _AppealScreenState();
}

class _AppealScreenState extends State<AppealScreen> {
  final _text = TextEditingController();
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _text.text.trim();
    if (message.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.api.appeal(widget.id, message);
    } on BookingApiException catch (e) {
      if (e.status != 409) return _fail();
    } on Object {
      return _fail();
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _fail() {
    if (mounted) {
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return UnsavedChangesGuard(
      listenable: _text,
      dirty: () => _text.text.trim().isNotEmpty && !_busy,
      child: AccountPage(title: s['restrictAppeal'], backLabel: s['detailsBack'], children: [
        TextField(key: const Key('appeal-text'), controller: _text, maxLength: 2000, minLines: 4, maxLines: 10, decoration: InputDecoration(hintText: s['restrictHint'])),
        if (_failed) Text(s['restrictFailed'], key: const Key('appeal-failed')),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: _text,
          builder: (context, _) => FilledButton(key: const Key('appeal-send'), onPressed: _busy || _text.text.trim().isEmpty ? null : _send, child: Text(s['restrictSend'])),
        ),
      ]),
    );
  }
}
