import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../disputes/disputes_api.dart';
import '../support/support_api.dart';
import '../ui/strings.dart';

class OverviewScreen extends StatefulWidget {
  const OverviewScreen({
    super.key,
    required this.disputes,
    required this.support,
    required this.onDisputes,
    required this.onSupport,
  });

  final DisputesApi disputes;
  final SupportApi support;
  final VoidCallback onDisputes;
  final VoidCallback onSupport;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  late Future<int?> _disputes;
  late Future<int?> _support;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _disputes = _count(widget.disputes.open);
    _support = _count(widget.support.open);
  }

  Future<int?> _count<T>(Future<List<T>> Function() fetch) async {
    try {
      return (await fetch()).length;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s['tabOverview']),
        actions: [
          IconButton(
            key: const Key('overview-refresh'),
            onPressed: () => setState(_load),
            icon: const Icon(Icons.refresh),
            tooltip: s['refresh'],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          LayoutBuilder(
            builder: (context, bounds) {
              final cardWidth = bounds.maxWidth >= 640
                  ? (bounds.maxWidth - ZSpace.md) / 2
                  : bounds.maxWidth;
              return Wrap(
                spacing: ZSpace.md,
                runSpacing: ZSpace.md,
                children: [
                  SizedBox(
                    width: cardWidth,
                    child: _QueueSummary(
                      key: const Key('overview-disputes'),
                      title: s['queue'],
                      icon: Icons.flag_outlined,
                      count: _disputes,
                      limit: 200,
                      onTap: widget.onDisputes,
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: _QueueSummary(
                      key: const Key('overview-support'),
                      title: s['supportQueue'],
                      icon: Icons.support_agent_outlined,
                      count: _support,
                      limit: 100,
                      onTap: widget.onSupport,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _QueueSummary extends StatelessWidget {
  const _QueueSummary({
    super.key,
    required this.title,
    required this.icon,
    required this.count,
    required this.limit,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Future<int?> count;
  final int limit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    return ZCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: t.titleMedium)),
              const SizedBox(width: ZSpace.sm),
              Icon(icon, color: colors.primary),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          FutureBuilder<int?>(
            future: count,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const ZSkeleton(width: 48);
              }
              final value = snapshot.data;
              if (value == null) {
                return Text(
                  s['overviewUnavailable'],
                  style: t.bodyMedium?.copyWith(color: colors.muted),
                );
              }
              return Text(
                value >= limit ? '≥$value' : '$value',
                style: t.headlineMedium,
              );
            },
          ),
        ],
      ),
    );
  }
}
