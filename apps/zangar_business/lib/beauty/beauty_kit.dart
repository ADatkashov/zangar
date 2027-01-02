import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/price_format.dart';
import 'beauty_strings.dart';
import 'beauty_v2.dart';

export 'beauty_v2.dart';

/// A V2 header over a body; [pills] sit under it, [bottom] is a pinned action area. A root screen also carries the
/// domain control.
class BeautyPage extends StatelessWidget {
  const BeautyPage({super.key, required this.title, required this.body, this.subtitle, this.pills, this.bottom, this.actions});
  final String title;
  final String? subtitle;
  final Widget body;
  final Widget? pills;
  final Widget? bottom;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BeautyHeader(
              title: title,
              subtitle: subtitle,
              pills: pills,
              actions: actions,
              onBack: Navigator.of(context).canPop() ? () => Navigator.of(context).maybePop() : null,
            ),
            Expanded(child: body),
            if (bottom != null)
              SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 12),
                child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 0), child: bottom),
              ),
          ],
        ),
      );
}

/// Loads once, shows skeleton, error or offline, and keeps the last data while reloading.
class BeautyLoad<T> extends StatefulWidget {
  const BeautyLoad({super.key, required this.load, required this.builder, this.refreshable = true});
  final Future<T> Function() load;

  /// False for forms: a pull must not replace what the user is typing.
  final bool refreshable;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<BeautyLoad<T>> createState() => _BeautyLoadState<T>();
}

class _BeautyLoadState<T> extends State<BeautyLoad<T>> {
  T? _data;
  BeautyException? _error;
  bool _loading = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    setState(() => _loading = true);
    try {
      final data = await widget.load();
      if (!mounted || generation != _generation) return;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } on BeautyException catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
      if (_data != null) showBeautyError(context, e);
    } on Object catch (error, stack) {
      // An answer the app cannot read must end in an error state, not an endless skeleton.
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'zangar_business'));
      if (!mounted || generation != _generation) return;
      const e = BeautyException('unexpected');
      setState(() {
        _error = e;
        _loading = false;
      });
      if (_data != null) showBeautyError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final data = _data;
    if (data != null) {
      final child = widget.builder(context, data, _reload);
      return widget.refreshable ? RefreshIndicator(onRefresh: _reload, child: child) : child;
    }
    final error = _error;
    if (error != null && !_loading) {
      return error.offline
          ? ZOfflineState(title: s['offlineTitle'], message: s['offlineBody'], retryLabel: s['retry'], onRetry: _reload)
          : ZErrorState(title: s['errorTitle'], message: s.error(error.code), retryLabel: s['retry'], onRetry: _reload);
    }
    return const Padding(
      key: Key('beauty-loading'),
      padding: EdgeInsets.all(ZSpace.md),
      child: Column(children: [ZSkeleton(height: 88), SizedBox(height: ZSpace.sm), ZSkeleton(height: 88)]),
    );
  }
}

void showBeautyError(BuildContext context, BeautyException e) {
  final s = BeautyStrings.of(context);
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.error(e.code))));
}

/// Runs a write; a refusal is told to the user. True when it succeeded.
Future<bool> beautyRun(BuildContext context, Future<Object?> Function() action) async {
  try {
    await action();
    return true;
  } on BeautyException catch (e) {
    if (context.mounted) showBeautyError(context, e);
    return false;
  }
}

/// A question with the action on top and the way out under it.
Future<bool> beautyConfirm(BuildContext context,
    {required String title, required String body, required String action, String? keep, bool danger = true}) async {
  final s = BeautyStrings.of(context);
  final z = ZV31.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 32),
          title: Text(title),
          content: Text(body, style: ZV31Text.body.copyWith(color: z.inkMuted)),
          actions: [
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, spacing: 8, children: [
              FilledButton(
                key: const Key('beauty-dialog-ok'),
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: danger ? z.dangerBg : null,
                    foregroundColor: danger ? z.dangerFg : null),
                onPressed: () => Navigator.pop(context, true),
                child: Text(action, textAlign: TextAlign.center),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(keep ?? s['cancel'], textAlign: TextAlign.center),
              ),
            ]),
          ],
        ),
      ) ??
      false;
}

ZStatusColors statusColors(BuildContext context, String status) {
  final z = ZangarColors.of(context);
  return switch (status) {
    'pending' || 'processing' => z.pending,
    'confirmed' || 'assigned' || 'in_progress' => z.confirmed,
    'accepted' || 'succeeded' => z.success,
    'disputed' => ZStatusColors(fg: z.danger, bg: z.danger.withValues(alpha: .14)),
    _ => z.neutral,
  };
}

/// Scrollable list body with the reference paddings and gaps; pull to refresh works even when short.
class BeautyList extends StatelessWidget {
  const BeautyList({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) => children[i],
      );
}

String money(int tenge) => formatPrice(tenge);
String clock(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String day(BuildContext context, DateTime d) => MaterialLocalizations.of(context).formatMediumDate(d);
String capitalized(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// City codes of the server in words (unknown codes are shown as sent).
String cityName(BeautyStrings s, String code) => BeautyStrings.table.containsKey('city_$code') ? s['city_$code'] : code;

String visitPrice(BeautyStrings s, bool from, int tenge) => from ? '${s['from']} ${money(tenge)}' : money(tenge);
