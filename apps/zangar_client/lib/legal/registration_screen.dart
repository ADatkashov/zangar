import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/scope.dart';
import '../shell/city_picker_screen.dart' show openCityPicker;
import '../shell/scope.dart';
import '../shell/user_profile.dart';
import '../ui/entry_frame.dart';
import '../ui/strings.dart';
import '../ui/unsaved_guard.dart';
import 'acceptance.dart';
import 'legal_screen.dart';

/// Registration (ref 28), shown once after the first sign-in of a user without a name. Name and surname go to the
/// profile API, the city to the city picker's existing API. Acceptance of the draft agreement is required to
/// continue and is recorded on the server.
class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key, required this.profile, this.legal});
  final UserProfile profile;

  /// The server's acceptance record; taken from the app's backend when not given.
  final LegalApi? legal;

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _name = TextEditingController();
  final _surname = TextEditingController();
  late final _terms = TapGestureRecognizer()..onTap = () => LegalScreen.open(context, LegalDoc.terms);
  late final _privacy = TapGestureRecognizer()..onTap = () => LegalScreen.open(context, LegalDoc.privacy);
  bool _accepted = false;
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    _surname.dispose();
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  bool get _canCreate => !_busy && _accepted && _name.text.trim().isNotEmpty;

  Future<void> _create() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    final legal = widget.legal ?? legalApi(CheckoutScope.of(context).api);
    final ok = await widget.profile.save(_name.text, surname: _surname.text);
    if (!mounted) return;
    if (ok) {
      if (legal != null) unawaited(recordLegalAcceptance(legal));
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  Widget _field(Key key, String label, TextEditingController controller, {String? hint}) => EntryLabelled(
        label: label,
        child: TextField(
          key: key,
          controller: controller,
          maxLength: UserProfile.maxLength,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(counterText: '', hintText: hint),
        ),
      );

  Widget _city(Strings s) {
    final home = ShellScope.of(context).home;
    return EntryLabelled(
      label: s['regCity'],
      child: ListenableBuilder(
        listenable: home,
        builder: (context, _) => InkWell(
          key: const Key('reg-city'),
          borderRadius: BorderRadius.circular(ZV31.of(context).radiusControl),
          onTap: () => openCityPicker(context),
          child: InputDecorator(
            decoration: const InputDecoration(suffixIcon: Icon(Icons.keyboard_arrow_down_rounded)),
            child: Text(home.cityName ?? s['regCityChoose'], style: ZV31Text.bodyStrong.copyWith(color: ZV31.of(context).ink)),
          ),
        ),
      ),
    );
  }

  Widget _consent(Strings s, ZV31 z) {
    final body = ZV31Text.caption.copyWith(color: z.ink);
    final link = body.copyWith(color: z.primary, fontWeight: FontWeight.w700);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Checkbox(key: const Key('reg-accept'), value: _accepted, semanticLabel: '${s['regAccept']} ${s['legalTerms']} ${s['regAnd']} ${s['legalPrivacy']}', onChanged: (v) => setState(() => _accepted = v ?? false)),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text.rich(
            TextSpan(style: body, children: [
              TextSpan(text: '${s['regAccept']} '),
              TextSpan(text: s['legalTerms'], style: link, recognizer: _terms),
              TextSpan(text: ' ${s['regAnd']} '),
              TextSpan(text: s['legalPrivacy'], style: link, recognizer: _privacy),
            ]),
            key: const Key('reg-links'),
          ),
        ),
      ),
    ]);
  }

  List<Widget> _content(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    return [
      Text(s['regBody'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
      const SizedBox(height: 16),
      _field(const Key('reg-name'), s['profileNameLabel'], _name),
      _field(const Key('reg-surname'), s['profileSurnameLabel'], _surname, hint: s['coOptional']),
      _city(s),
      _consent(s, z),
      if (_failed) ...[
        const SizedBox(height: 10),
        Text(s['regFailed'], key: const Key('reg-failed'), style: ZV31Text.caption.copyWith(color: z.dangerFg)),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return UnsavedChangesGuard(
      listenable: Listenable.merge([_name, _surname]),
      dirty: () => !_busy && (_name.text.isNotEmpty || _surname.text.isNotEmpty),
      child: EntryFrame(
        title: s['regTitle'],
        backLabel: s['back'],
        onBack: () => Navigator.of(context).maybePop(),
        bodyKey: const Key('registration'),
        children: (context) => _content(context, s),
        footer: [FilledButton(key: const Key('reg-create'), onPressed: _canCreate ? _create : null, child: Text(s['regCreate']))],
      ),
    );
  }
}
