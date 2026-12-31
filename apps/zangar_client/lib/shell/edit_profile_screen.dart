import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_api.dart' show formatPhone;
import '../account/avatar_sheet.dart';
import '../checkout/scope.dart';
import '../payments/payment_config.dart';
import '../payments/order_payment_entry.dart' show paymentScreenFor;
import '../payments/payment_history_screen.dart';
import '../payments/payment_methods_screen.dart';
import '../payments/payments_api.dart';
import '../security/security_api.dart';
import '../security/security_screen.dart';
import '../ui/ref_colors.dart';
import '../ui/ref_widgets.dart' show RefGradientButton;
import '../ui/strings.dart';
import 'addresses_screen.dart';
import 'scope.dart';
import 'language_settings_screen.dart' show LanguageSettingsScreen;
import 'user_profile.dart';
import '../ui/unsaved_guard.dart';

/// Edit profile (ref 20): person card, personal-data name/surname fields, language row,
/// passkey status row, addresses/payment-methods shortcuts, save. Elements the contract
/// cannot support are absent and recorded: password row (consumer sign-in is phone OTP), notification toggles (no push/preferences
/// contract — toggles would control nothing).
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final _name = TextEditingController(text: widget.profile.displayName ?? '');
  late final _surname = TextEditingController(text: widget.profile.surname ?? '');
  bool _busy = false;
  bool _failed = false;
  bool? _passkeySet;
  String? _defaultMethodLabel;
  bool _savedCards = false;
  bool _started = false;
  // What the fields were last filled with: only an untouched field follows a later answer.
  String _shownName = '', _shownSurname = '';

  void _fill() {
    final name = widget.profile.displayName ?? '', surname = widget.profile.surname ?? '';
    if (name != _shownName && _name.text == _shownName) _name.text = name;
    if (surname != _shownSurname && _surname.text == _shownSurname) _surname.text = surname;
    _shownName = name;
    _shownSurname = surname;
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _shownName = _name.text;
    _shownSurname = _surname.text;
    widget.profile.addListener(_fill);
    // A profile that failed to load at start (offline) is asked for again; after this frame, as it notifies.
    if (!widget.profile.loaded) unawaited(Future.microtask(widget.profile.load));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _loadExtras();
      ShellScope.of(context).addresses.sync();
    }
  }

  @override
  void dispose() {
    widget.profile.removeListener(_fill);
    _name.dispose();
    _surname.dispose();
    super.dispose();
  }

  Future<void> _loadExtras() async {
    final api = CheckoutScope.of(context).api;
    if (api is SecurityApi) {
      try {
        final creds = await (api as SecurityApi).credentials();
        if (mounted) setState(() => _passkeySet = creds.any((c) => c.isPasskey));
      } on Object {
        // Unknown: the row shows no value instead of a guessed state.
      }
    }
    if (api is PaymentsApi) {
      final config = await loadPaymentConfig(api as PaymentsApi);
      if (!config.savedCards) return;
      if (mounted) setState(() => _savedCards = true);
      try {
        final methods = await (api as PaymentsApi).methods();
        PaymentMethod? found;
        for (final m in methods) {
          if (m.isDefault) found = m;
        }
        found ??= methods.isEmpty ? null : methods.first;
        if (mounted && found != null) setState(() => _defaultMethodLabel = '•••• ${found!.last4}');
      } on Object {
        // Unknown payment methods: the row shows no value.
      }
    }
  }

  /// The person card follows the fields being edited (and falls back to the saved name).
  String get _draftName {
    final typed = '${_name.text.trim()} ${_surname.text.trim()}'.trim();
    return typed.isNotEmpty ? typed : (widget.profile.fullName ?? '');
  }

  Future<void> _save() async {
    if (_busy) return;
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

  String _addressesWord(Strings s, int n) {
    if (s.lang == 'kk') return s['addrWordOne'];
    if (s.lang == 'en') return n == 1 ? s['addrWordOne'] : s['addrWordMany'];
    final m100 = n % 100;
    final m10 = n % 10;
    if (m100 >= 11 && m100 <= 14) return s['addrWordMany'];
    if (m10 == 1) return s['addrWordOne'];
    if (m10 >= 2 && m10 <= 4) return s['addrWordFew'];
    return s['addrWordMany'];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final book = ShellScope.of(context).addresses;
    double u(double ref) => context.hpx(ref);

    SecurityApi securityApi() {
      final api = CheckoutScope.of(context).api;
      return api is SecurityApi ? api as SecurityApi : const NotConnectedSecurityApi();
    }

    void push(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

    Widget sectionTitle(String text) => Padding(
          padding: EdgeInsets.fromLTRB(u(37), u(28), u(37), u(14)),
          child: Text(text, style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink)),
        );

    Widget card(List<Widget> rows) => Container(
          margin: EdgeInsets.symmetric(horizontal: u(37)),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(u(24)),
            border: Border.all(color: c.cardBorder.withValues(alpha: 0.55)),
          ),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) Divider(height: 1, indent: u(30), endIndent: u(30), color: c.cardBorder),
                rows[i],
              ],
            ],
          ),
        );

    // Reference rows carry a bare outlined glyph (no tile), which keeps every row near 76 u high.
    Widget iconTile(IconData icon) => SizedBox(width: u(52), height: u(52), child: Icon(icon, size: u(44), color: c.accent));

    Widget navRow({required Key key, required IconData icon, required String label, String? value, Widget? valueWidget, required VoidCallback onTap}) {
      return InkWell(
        key: key,
        borderRadius: BorderRadius.circular(u(24)),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
          padding: EdgeInsets.symmetric(horizontal: u(28), vertical: u(13)),
          child: Row(
            children: [
              iconTile(icon),
              SizedBox(width: u(22)),
              Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(30), weight: FontWeight.w600, color: c.ink))),
              ?valueWidget,
              if (value != null) Flexible(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), color: c.hint))),
              SizedBox(width: u(10)),
              Icon(Icons.chevron_right_rounded, size: u(40), color: c.hint),
            ],
          ),
        ),
        ),
      );
    }

    Widget nameField({required Key key, required String label, required TextEditingController controller, required IconData icon}) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
        padding: EdgeInsets.symmetric(horizontal: u(28), vertical: u(13)),
        child: Row(
          children: [
            iconTile(icon),
            SizedBox(width: u(22)),
            SizedBox(width: u(190), child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(30), weight: FontWeight.w600, color: c.ink))),
            Expanded(
              child: TextField(
                key: key,
                controller: controller,
                textAlign: TextAlign.right,
                maxLength: UserProfile.maxLength,
                onChanged: (_) => setState(() {}),
                style: zHomeText(size: u(30), color: c.ink), textAlignVertical: TextAlignVertical.center,
                decoration: const InputDecoration(constraints: BoxConstraints(minHeight: 48), isDense: true, contentPadding: EdgeInsets.zero, counterText: '', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none),
              ),
            ),
          ],
        ),
        ),
      );
    }

    return UnsavedChangesGuard(listenable: Listenable.merge([_name, _surname]), dirty: () => !_busy && (_name.text != (widget.profile.displayName ?? '') || _surname.text != (widget.profile.surname ?? '')), child: Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          return ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(builder: (context) {
              return Column(
                children: [
                  ZCheckoutHeader(title: s['profileEditTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                  Expanded(
                    child: ListView(
                      key: const Key('edit-profile'),
                      padding: EdgeInsets.fromLTRB(0, u(16), 0, u(32)),
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: u(37)),
                          child: Container(
                            padding: EdgeInsets.all(u(20)),
                            decoration: BoxDecoration(
                              color: c.card,
                              borderRadius: BorderRadius.circular(u(24)),
                              border: Border.all(color: c.cardBorder.withValues(alpha: 0.55)),
                            ),
                            child: Row(
                              children: [
                                EditablePhoto(profile: widget.profile, name: _draftName, size: u(150)),
                                SizedBox(width: u(26)),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                                    Text(
                                      _draftName.isEmpty ? s['profileNamePrompt'] : _draftName,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.2),
                                    ),
                                    if (widget.profile.phone != null) Text(formatPhone(widget.profile.phone!), key: const Key('edit-profile-phone'), style: zHomeText(size: u(28), color: c.hint)),
                                  ]),
                                ),
                              ],
                            ),
                          ),
                        ),
                        sectionTitle(s['profilePersonalData']),
                        card([
                          nameField(key: const Key('profile-name'), label: s['profileNameLabel'], controller: _name, icon: Icons.person_outline_rounded),
                          nameField(key: const Key('profile-surname'), label: s['profileSurnameLabel'], controller: _surname, icon: Icons.person_outline_rounded),
                          navRow(
                            key: const Key('profile-language-row'),
                            icon: Icons.language_rounded,
                            label: s['language'],
                            value: s['langName'],
                            onTap: () => push(const LanguageSettingsScreen()),
                          ),
                        ]),
                        sectionTitle(s['secTitle']),
                        card([
                          navRow(
                            key: const Key('profile-passkey-row'),
                            icon: Icons.key_rounded,
                            label: s['profilePasskey'],
                            valueWidget: _passkeySet == true
                                ? Row(mainAxisSize: MainAxisSize.min, children: [
                                    Icon(Icons.check_circle_rounded, size: u(36), color: const Color(0xFF0E7A45)),
                                    SizedBox(width: u(10)),
                                    Text(s['secPasskeySet'], style: zHomeText(size: u(28), weight: FontWeight.w600, color: c.ink)),
                                  ])
                                : null,
                            onTap: () => push(SecurityScreen(api: securityApi())),
                          ),
                        ]),
                        sectionTitle(s['profileOther']),
                        card([
                          ListenableBuilder(
                            listenable: book,
                            builder: (context, _) => navRow(
                              key: const Key('profile-addresses-row'),
                              icon: Icons.location_on_outlined,
                              label: s['myAddresses'],
                              value: '${book.items.length} ${_addressesWord(s, book.items.length)}',
                              onTap: () => push(const AddressesScreen()),
                            ),
                          ),
                          navRow(
                            key: const Key('profile-payments-row'),
                            icon: _savedCards ? Icons.credit_card_rounded : Icons.receipt_long_outlined,
                            label: _savedCards ? s['paymentMethods'] : s['paymentHistory'],
                            value: _defaultMethodLabel,
                            onTap: () => push(_savedCards ? PaymentMethodsScreen(api: paymentsApiOf(context)) : PaymentHistoryScreen(api: paymentsApiOf(context), payScreen: _payScreen(paymentsApiOf(context)))),
                          ),
                        ]),
                        if (_failed) ...[
                          SizedBox(height: u(20)),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: u(37)),
                            child: Text(s['profileNameFailed'], key: const Key('profile-name-failed'), style: zHomeText(size: u(27), color: refDanger, height: 1.3)),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(28)),
                      child: RefGradientButton(
                        buttonKey: const Key('profile-save-changes'),
                        label: s['profileSaveChanges'],
                        onPressed: _busy ? null : _save,
                      ),
                    ),
                  ),
                ],
              );
            }),
          );
        }),
      ),
    ));
  }
}

Widget Function(PaymentIntent) _payScreen(PaymentsApi api) => (p) => paymentScreenFor(api, p);
