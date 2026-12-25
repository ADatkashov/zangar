import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/scope.dart';
import '../shell/city_api.dart';
import '../shell/city_picker_screen.dart';
import '../shell/scope.dart';
import '../shell/user_profile.dart';
import '../ui/ref_colors.dart';
import '../ui/ref_widgets.dart' show RefGradientButton;
import '../ui/sign_in_header.dart';
import '../ui/strings.dart';
import '../ui/unsaved_guard.dart';
import 'legal_screen.dart';

/// Registration (ref 28), shown once after the first sign-in of a user without a name. Name and surname go to the
/// profile API, the city to the city picker's existing API. Acceptance of the draft agreement is required to
/// continue; the server has no record of it yet (recorded deviation).
class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key, required this.profile});
  final UserProfile profile;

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
    final ok = await widget.profile.save(_name.text, surname: _surname.text);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  Future<void> _chooseCity() async {
    final api = CheckoutScope.of(context).api;
    final home = ShellScope.of(context).home;
    final cities = api is CitiesApi ? api as CitiesApi : const NotConnectedCitiesApi();
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => CityPickerScreen(api: cities, lang: Strings.of(context).lang, currentSlug: home.data?.city.slug)),
    );
    if (changed == true) await home.refresh();
  }

  /// Reference layout: the caption sits above a lilac-bordered field.
  Widget _labelled(String label, Widget field) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ExcludeSemantics(child: Text(label, style: zHomeText(size: 14, weight: FontWeight.w700, color: ZHomeColors.of(context).ink))),
          const SizedBox(height: 6),
          field,
        ]),
      );

  InputDecoration _decoration(IconData icon, {Widget? suffix}) {
    final c = ZHomeColors.of(context);
    OutlineInputBorder border(Color color) => OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: color));
    final idle = border(c.accent.withValues(alpha: 0.25));
    return InputDecoration(filled: true, fillColor: c.card, counterText: '', prefixIcon: Icon(icon), suffixIcon: suffix, border: idle, enabledBorder: idle, focusedBorder: border(c.accent));
  }

  Widget _field(Key key, String label, TextEditingController controller) => _labelled(
        label,
        Semantics(
          label: label,
          child: TextField(
            key: key,
            controller: controller,
            maxLength: UserProfile.maxLength,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: _decoration(Icons.person_outline_rounded),
          ),
        ),
      );

  Widget _city(Strings s) {
    final home = ShellScope.of(context).home;
    return _labelled(
      s['regCity'],
      ListenableBuilder(
        listenable: home,
        builder: (context, _) => InkWell(
          key: const Key('reg-city'),
          borderRadius: BorderRadius.circular(14),
          onTap: _chooseCity,
          child: InputDecorator(
            decoration: _decoration(Icons.location_on_outlined, suffix: const Icon(Icons.keyboard_arrow_down_rounded)),
            child: Text(home.data?.city.name ?? s['regCityChoose']),
          ),
        ),
      ),
    );
  }

  Widget _consent(Strings s, ZHomeColors c) {
    final link = zHomeText(size: 14, weight: FontWeight.w700, color: c.accent);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Checkbox(key: const Key('reg-accept'), value: _accepted, semanticLabel: '${s['regAccept']} ${s['legalTerms']} ${s['regAnd']} ${s['legalPrivacy']}', onChanged: (v) => setState(() => _accepted = v ?? false)),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text.rich(
            TextSpan(style: zHomeText(size: 14, color: c.ink, height: 1.4), children: [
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

  List<Widget> _content(Strings s, ZHomeColors c) => [
        const SignInBrandHeader(),
        const SizedBox(height: 20),
        Text(s['regTitle'], textAlign: TextAlign.center, style: zHomeText(size: 26, weight: FontWeight.w800, color: c.ink)),
        const SizedBox(height: 8),
        Text(s['regBody'], textAlign: TextAlign.center, style: zHomeText(size: 14, color: c.hint, height: 1.4)),
        const SizedBox(height: 22),
        _field(const Key('reg-name'), s['profileNameLabel'], _name),
        _field(const Key('reg-surname'), s['profileSurnameLabel'], _surname),
        _city(s),
        const SizedBox(height: 10),
        _consent(s, c),
        if (_failed) ...[
          const SizedBox(height: 10),
          Text(s['regFailed'], key: const Key('reg-failed'), style: zHomeText(size: 13, color: refDanger)),
        ],
        const SizedBox(height: 18),
        RefGradientButton(buttonKey: const Key('reg-create'), label: s['regCreate'], onPressed: _canCreate ? _create : null),
      ];

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return UnsavedChangesGuard(
      listenable: Listenable.merge([_name, _surname]),
      dirty: () => !_busy && (_name.text.isNotEmpty || _surname.text.isNotEmpty),
      child: Scaffold(
        backgroundColor: c.page,
        appBar: AppBar(backgroundColor: c.page, leading: BackButton(color: c.accent)),
        body: SafeArea(
          child: ListView(key: const Key('registration'), padding: const EdgeInsets.fromLTRB(24, 0, 24, 32), children: _content(s, c)),
        ),
      ),
    );
  }
}
