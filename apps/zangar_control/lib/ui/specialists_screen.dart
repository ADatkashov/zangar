import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart' show ControlApiException;
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../realtime/live.dart';
import '../shell/control_backends.dart';
import '../shell/shell_layout.dart';
import 'access_denied_screen.dart';
import 'business_specialists.dart';
import 'finance_v31.dart';
import 'localization/wire_strings.dart';
import 'specialist_requests_view.dart';
import 'specialist_services_view.dart';
import 'strings.dart';

/// Specialists section (slots 026, 028-029, 033-034): global list across all
/// partner tenants with search/link filters; a row opens the specialist dialog
/// with the existing verification, restriction and Pro-account linking actions.
/// Not faked: the onboarding-applications queue (slot 027 — specialists are
/// created by partners, there is no application entity/endpoint), specialist
/// services (032), and
/// availability control (035 — Pro self-service).
class SpecialistsScreen extends StatefulWidget {
  const SpecialistsScreen({super.key, required this.api, this.orders, this.onGoHome, this.onGoSettings});
  final PartnersApi api;
  final ControlOrdersApi? orders;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<SpecialistsScreen> createState() => _SpecialistsScreenState();
}

class _SpecialistsScreenState extends State<SpecialistsScreen> {
  String _query = '';
  final _search = TextEditingController();
  int _tab = 0; // 0 specialists, 1 connection requests (027), 2 specialist services (032)

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hub = ControlBackends.maybeOf(context)?.specialistRequests;
    return Scaffold(
      body: V31Surface(
        child: hub == null || _tab == 0
            ? BusinessSpecialists(
                partners: widget.api,
                orders: widget.orders,
                query: _query,
                linkFilter: true,
                rowKey: 'specialist',
                topics: LiveTopics.specialists,
                header: _listHeader,
                error: _errorBody,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _top(context),
                  Expanded(
                    child: _tab == 1
                        ? SpecialistRequestsView(key: const Key('sp-requests'), api: hub)
                        : SpecialistServicesView(key: const Key('sp-services'), api: hub),
                  ),
                ],
              ),
      ),
    );
  }

  /// The title (only outside the shell, which shows it itself) and the section chips.
  Widget _top(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final hub = ControlBackends.maybeOf(context)?.specialistRequests;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!ShellTitle.above(context))
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isShellCompact(context))
                  Text(s['tabSpecialists'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleLarge),
                Text(
                  s['spSubtitle'],
                  key: const Key('sp-subtitle'),
                  maxLines: sectionSubtitleLines(context),
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyMedium,
                ),
              ],
            ),
          ),
        if (hub != null)
          V31Chips(
            chips: [
              for (final (i, key) in const [(0, 'spTabList'), (1, 'spTabRequests'), (2, 'spTabServices')])
                V31Chip(
                  label: WireStrings.of(context)[key],
                  selected: _tab == i,
                  onTap: () => setState(() => _tab = i),
                ),
            ],
          ),
      ],
    );
  }

  Widget _listHeader(BuildContext context, VoidCallback reload) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _top(context),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('sp-search'),
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: s['spSearchHint'],
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                  ),
                ),
              ),
              IconButton(
                key: const Key('sp-refresh'),
                tooltip: s['refresh'],
                onPressed: reload,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _errorBody(Object error, VoidCallback retry) {
    final s = Strings.of(context);
    if (error is ControlApiException && error.forbidden) {
      return AccessDeniedScreen(key: const Key('forbidden'), onHome: widget.onGoHome, onSettings: widget.onGoSettings);
    }
    return ZErrorState(
      key: const Key('sp-error'),
      title: s['dirFailed'],
      message: s['dirFailed'],
      retryLabel: s['retry'],
      onRetry: retry,
    );
  }
}
