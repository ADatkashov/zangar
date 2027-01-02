import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import '../ui/strings.dart';
import 'profile_green_scaffold.dart';

/// Read-only profile page that loads the specialist's server profile (`/pro/me`), shows a skeleton
/// while loading and the shared retry state on failure; [builder] lays out the loaded profile.
class ProfileMeScreen extends StatefulWidget {
  const ProfileMeScreen({
    super.key,
    required this.api,
    required this.titleKey,
    required this.builder,
  });

  final JobsApi api;

  /// Strings key of the app bar title.
  final String titleKey;
  final List<Widget> Function(BuildContext context, ProMe me) builder;

  @override
  State<ProfileMeScreen> createState() => _ProfileMeScreenState();
}

class _ProfileMeScreenState extends State<ProfileMeScreen> {
  ProMe? _me;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await widget.api.me();
      if (mounted) {
        setState(() {
          _me = me;
          _error = null;
        });
      }
    } catch (e) {
      // A failed silent re-read keeps the profile that is shown.
      if (mounted && _me == null) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {RealtimeTopics.availability, RealtimeTopics.review, RealtimeTopics.membership},
    onRefresh: _load,
    child: _page(context),
  );

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    final me = _me;
    return ProfileGreenScaffold(
      title: s[widget.titleKey],
      body: _error != null
          ? ZErrorState(
              title: s['loadFailedTitle'],
              message: s['loadFailedBody'],
              retryLabel: s['retry'],
              onRetry: _load,
            )
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
              children: [
                if (me == null) const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: ZSkeleton(height: 120)),
                if (me != null) ...widget.builder(context, me),
              ],
            ),
    );
  }
}
