import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'app_lock.dart';
import 'gate.dart';
import 'strings.dart';

/// Lays out the parts of the setting in an app's own row style.
typedef AppLockSettingLayout = Widget Function(BuildContext context, String title, String subtitle, Widget toggle);

/// «Profile → Security → Biometric sign-in». Renders nothing where no [AppLockScope] is installed (web, test hosts).
class AppLockSetting extends StatefulWidget {
  const AppLockSetting({super.key, this.layout, this.padding = EdgeInsets.zero});

  /// The default is a card with icon, two lines and the switch.
  final AppLockSettingLayout? layout;
  final EdgeInsetsGeometry padding;

  @override
  State<AppLockSetting> createState() => _AppLockSettingState();
}

class _AppLockSettingState extends State<AppLockSetting> {
  Future<bool>? _available;
  LockProblem? _problem;

  Future<void> _set(AppLock lock, bool on) async {
    setState(() => _problem = null);
    final problem = on
        ? await lock.enable(appLockPrompt(context, 'reasonEnable'))
        : await lock.disable(appLockPrompt(context, 'reasonDisable'));
    if (mounted) setState(() => _problem = problem);
  }

  @override
  Widget build(BuildContext context) {
    final lock = AppLockScope.maybeOf(context);
    if (lock == null) return const SizedBox.shrink();
    _available ??= lock.available();
    return FutureBuilder<bool>(
      future: _available,
      builder: (context, snapshot) {
        final available = snapshot.data ?? false;
        final subtitle = _problem != null
            ? appLockProblemText(context, _problem!)
            : appLockText(context, snapshot.hasData && !available && !lock.enabled ? 'noBiometrics' : 'settingSub');
        final toggle = Switch(
          key: const Key('app-lock-switch'),
          value: lock.enabled,
          onChanged: lock.busy || (!available && !lock.enabled) ? null : (on) => _set(lock, on),
        );
        return Padding(
          padding: widget.padding,
          child: MergeSemantics(child: (widget.layout ?? _card)(context, appLockText(context, 'setting'), subtitle, toggle)),
        );
      },
    );
  }

  Widget _card(BuildContext context, String title, String subtitle, Widget toggle) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ZCard(
      key: const Key('app-lock-setting'),
      child: Row(children: [
        SizedBox.square(dimension: 40, child: Icon(Icons.fingerprint, color: z.primary, size: 30)),
        const SizedBox(width: 14), // the icon column of the apps' security rows
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
            Text(subtitle, style: t.bodyMedium?.copyWith(color: z.muted)),
          ]),
        ),
        const SizedBox(width: ZSpace.xs),
        toggle,
      ]),
    );
  }
}
