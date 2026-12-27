import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../auth/pro_auth.dart';
import '../location/location_sharing.dart';
import 'location_sharing_scope.dart';
import 'pro_palette.dart';
import 'strings.dart';

/// What lives as long as the signed-in app, above the navigator: the realtime connection and location sharing.
/// Both end on sign-out or expiry and rest in the background. While sharing is on, a bar says so on every screen.
class ProLiveHost extends StatefulWidget {
  const ProLiveHost({super.key, required this.auth, this.realtime, this.sharing, required this.child});

  final ProAuth auth;
  final RealtimeClient? realtime;
  final LocationSharing? sharing;
  final Widget child;

  @override
  State<ProLiveHost> createState() => _ProLiveHostState();
}

class _ProLiveHostState extends State<ProLiveHost> with WidgetsBindingObserver {
  bool get _signedIn => widget.auth.phase == ProAuthPhase.signedIn;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.auth.addListener(_onAuth);
  }

  @override
  void dispose() {
    widget.auth.removeListener(_onAuth);
    WidgetsBinding.instance.removeObserver(this);
    widget.sharing?.halt(notify: false);
    super.dispose();
  }

  void _onAuth() {
    if (!_signedIn) widget.sharing?.halt();
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        widget.sharing?.resume();
      case AppLifecycleState.paused || AppLifecycleState.detached || AppLifecycleState.hidden:
        widget.sharing?.pause();
      case AppLifecycleState.inactive:
        break; // a system dialog, e.g. the location permission itself
    }
  }

  @override
  Widget build(BuildContext context) => RealtimeHost(
    client: widget.realtime,
    signedIn: _signedIn,
    child: LocationSharingScope(
      sharing: widget.sharing,
      child: Builder(builder: _withBar),
    ),
  );

  /// The tree keeps one shape with and without the bar, so the navigator below never loses its state.
  Widget _withBar(BuildContext context) {
    final sharing = LocationSharingScope.of(context);
    final on = sharing?.jobId != null;
    return Column(
      children: [
        if (on) _SharingBar(sharing: sharing!) else const SizedBox.shrink(),
        Expanded(child: MediaQuery.removePadding(context: context, removeTop: on, child: widget.child)),
      ],
    );
  }
}

class _SharingBar extends StatelessWidget {
  const _SharingBar({required this.sharing});
  final LocationSharing sharing;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Material(
      key: const Key('location-sharing-bar'),
      color: ProPalette.emeraldDeep,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, 2, ZSpace.xs, 2),
          child: Row(
            children: [
              const Icon(Icons.my_location, color: Colors.white, size: 18),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Text(
                  s[sharing.issue == null ? 'shareOn' : 'shareOnNotSent'],
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                key: const Key('location-sharing-bar-stop'),
                onPressed: sharing.stop,
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: Text(s['shareStopShort']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
