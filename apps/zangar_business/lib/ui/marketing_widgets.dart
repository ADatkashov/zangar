import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'biz_states.dart';
import '../marketing/marketing_api.dart';
import 'strings.dart';

/// Loading, offline and error around one request; pull to refresh reloads it.
class MarketingLoad<T> extends StatefulWidget {
  const MarketingLoad({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<MarketingLoad<T>> createState() => _MarketingLoadState<T>();
}

class _MarketingLoadState<T> extends State<MarketingLoad<T>> {
  late Future<T> _future = widget.load();

  Future<void> _reload() async {
    final next = widget.load();
    setState(() {
      _future = next;
    });
    try {
      await next;
    } catch (_) {
      // The builder below shows the failure.
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return ListView(
            key: const Key('mkt-loading'),
            padding: const EdgeInsets.all(ZSpace.md),
            children: const [ZSkeleton(height: 110), SizedBox(height: ZSpace.md), ZSkeleton(height: 110)],
          );
        }
        final error = snapshot.error;
        if (error == null) {
          return RefreshIndicator(onRefresh: _reload, child: widget.builder(context, snapshot.data as T, _reload));
        }
        if (error is! MarketingException) {
          return BizOfflineState(
            key: const Key('mkt-offline'),
            title: s['offlineTitle'],
            message: s['offlineStateBody'],
            retryLabel: s['retry'],
            onRetry: _reload,
          );
        }
        if (error.code == 'feature_disabled') {
          return ZStateView(key: const Key('mkt-off'), icon: Icons.local_offer_outlined, title: s['mktOff'], message: s['mktOffBody']);
        }
        if (error.status == 403) return BizNoAccessState(key: const Key('mkt-failed'), message: s['mktForbidden']);
        return BizErrorState(
          key: const Key('mkt-failed'),
          title: s['mktLoadFailed'],
          message: s['loadFailedBody'],
          retryLabel: s['retry'],
          onRetry: _reload,
        );
      },
    );
  }
}

/// Label and value on one row; wraps instead of overflowing at large text.
class MarketingFact extends StatelessWidget {
  const MarketingFact(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: Text(label, style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted))),
          const SizedBox(width: ZSpace.sm),
          Expanded(flex: 2, child: Text(value, textAlign: TextAlign.end, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}
