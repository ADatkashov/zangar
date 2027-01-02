import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../auth/control_auth.dart';
import '../config.dart';
import 'dispute_v31.dart' show v31Scope;
import 'localization/settings_v31_loc.dart';
import 'settings/v31_parts.dart' show V31TabChip;
import 'strings.dart';

/// Sign-in page. The phone and SMS-code screens live in the app (ADR-009); the system browser is only the fallback, and for a
/// production Control (password + TOTP, no SMS) the only path.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.auth, this.onLanguage, this.nativePhoneOverride});

  /// Test seam for the design captures: forces the in-app phone form on or off. Production passes null.
  final bool? nativePhoneOverride;
  final ValueChanged<String>? onLanguage;
  final ControlAuth auth;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  late final PhoneSignInController _phone = PhoneSignInController(
    requestCode: widget.auth.session.requestPhoneCode,
    verifyCode: widget.auth.session.verifyPhoneCode,
    onSignedIn: widget.auth.completeNative,
    onBrowserFallback: widget.auth.signIn,
  );

  /// In-app phone sign-in is on for this build.
  bool get _nativePhone =>
      widget.nativePhoneOverride ?? (!widget.auth.isWeb && AppConfig.environmentLabel.toUpperCase() == 'DEV');

  @override
  void dispose() {
    if (_nativePhone) _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  /// Width from which the brand panel stands beside the form.
  static const _wide = 900.0;

  Widget _view(BuildContext context) {
    final z = ZV31.of(context);
    return Scaffold(
      backgroundColor: z.bg,
      body: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < _wide) return SafeArea(child: _form(context, phone: true));
          // The frame's 640 of 1440.
          final brand = (box.maxWidth * 640 / 1440).clamp(360.0, 640.0);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: brand, child: _brand(context)),
              Expanded(child: SafeArea(child: _form(context, phone: false))),
            ],
          );
        },
      ),
    );
  }

  Widget _wordmark(BuildContext context) {
    final z = ZV31.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: SizedBox(width: 24, height: 20, child: CustomPaint(painter: ZangarMarkPainter(z.primary))),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text.rich(
            TextSpan(
              text: 'ZANGAR ',
              style: ZV31Text.title.copyWith(color: z.ink),
              children: [
                TextSpan(
                  text: 'Control',
                  style: TextStyle(color: z.primary),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// The left panel: the frame's photograph is not an app asset, so the panel stays plain behind the brand card.
  Widget _brand(BuildContext context) {
    final z = ZV31.of(context);
    return ColoredBox(
      color: z.surfaceAlt,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(48),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: z.surface, borderRadius: BorderRadius.circular(z.radiusCard)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                _wordmark(context),
                Text(SettingsV31Strings.of(context)['brandLine'], style: ZV31Text.title.copyWith(color: z.ink)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _languages(BuildContext context) {
    final current = Localizations.localeOf(context).languageCode;
    return Wrap(
      key: const Key('sign-in-language'),
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (code, name) in const [('ru', 'Русский'), ('kk', 'Қазақша'), ('en', 'English')])
          V31TabChip(
            key: Key('sign-in-lang-$code'),
            label: name,
            selected: current == code,
            onTap: () => widget.onLanguage!(code),
          ),
      ],
    );
  }

  Widget _form(BuildContext context, {required bool phone}) {
    final auth = widget.auth;
    final s = Strings.of(context);
    final own = SettingsV31Strings.of(context);
    final z = ZV31.of(context);
    final busy = auth.phase == ControlAuthPhase.signingIn;
    final note = switch (auth.phase) {
      ControlAuthPhase.cancelled => s['signInCancelled'],
      ControlAuthPhase.failed => s['signInFailed'],
      ControlAuthPhase.sessionExpired => s['sessionExpired'],
      ControlAuthPhase.signingIn => s['signingIn'],
      _ => null,
    };
    final native = _nativePhone && !busy;
    final intro = <Widget>[
      Text(s['signInTitle'], key: const Key('sign-in-title'), style: ZV31Text.title.copyWith(color: z.ink, fontSize: 28)),
      const SizedBox(height: 12),
      // The in-app form signs in by phone code, so it does not promise a password.
      Text(native ? s['controlIntro'] : own['signInLead'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
    ];
    final action = <Widget>[
      if (native)
        PhoneSignInView(
          controller: _phone,
          showLabel: false,
          fieldStyle: PhoneFieldStyle(
            fill: z.surface,
            border: z.controlBorder,
            radius: z.radiusControl,
            height: 56,
            text: ZV31Text.subtitle.copyWith(color: z.ink),
          ),
          submitStyle: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
        )
      else
        FilledButton.icon(
          key: const Key('sign-in'),
          onPressed: busy ? null : auth.signIn,
          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
          icon: const Icon(Icons.verified_user_outlined, size: 20),
          label: Text(s['signIn']),
        ),
      if (note != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            note,
            key: const Key('sign-in-note'),
            style: ZV31Text.body.copyWith(color: auth.phase == ControlAuthPhase.failed ? z.dangerFg : z.inkMuted),
          ),
        ),
      const SizedBox(height: 16),
      Row(
        spacing: 8,
        children: [
          ZV31Icon(ZV31Glyph.lock, size: 16, color: z.inkMuted),
          Expanded(
            child: Text(own['secureStaff'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ),
        ],
      ),
    ];
    final languages = widget.onLanguage == null ? null : _languages(context);
    if (!phone) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(ZSpace.lg),
          child: SizedBox(
            width: 400,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...intro,
                const SizedBox(height: 16),
                ...action,
                if (languages != null) ...[const SizedBox(height: 20), languages],
              ],
            ),
          ),
        ),
      );
    }
    // Phone: brand, text and language at the top, the action at the bottom.
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.all(ZSpace.md),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: (box.maxHeight - ZSpace.md * 2).clamp(0, double.infinity)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _wordmark(context),
                  const SizedBox(height: 32),
                  ...intro,
                  if (languages != null) ...[const SizedBox(height: 16), languages],
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: action),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
