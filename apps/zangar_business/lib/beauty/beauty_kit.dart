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
                child: Padding(padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.sm), child: bottom),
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

Future<bool> beautyConfirm(BuildContext context, {required String title, required String body, required String action, String? keep}) async {
  final s = BeautyStrings.of(context);
  final scheme = Theme.of(context).colorScheme;
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          title: Text(title),
          content: Text(body),
          actions: [
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(keep ?? s['cancel'], textAlign: TextAlign.center, maxLines: 2),
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: FilledButton(
                  key: const Key('beauty-dialog-ok'),
                  style: FilledButton.styleFrom(
                      backgroundColor: scheme.error, foregroundColor: scheme.onError, padding: const EdgeInsets.symmetric(horizontal: 4)),
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(action),
                ),
              ),
            ]),
          ],
        ),
      ) ??
      false;
}

class BeautyChip extends StatelessWidget {
  const BeautyChip(this.label, this.colors, {super.key});
  final String label;
  final ZStatusColors colors;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: colors.bg, borderRadius: BorderRadius.circular(99)),
        child: Text(label, style: TextStyle(color: colors.fg, fontSize: 12, fontWeight: FontWeight.w600)),
      );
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

/// Rows as separate cards, as in the V2 lists.
class BeautyRows extends StatelessWidget {
  const BeautyRows({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, child) in children.indexed)
          Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : ZSpace.sm), child: BeautyCard(padding: EdgeInsets.zero, child: child)),
      ]);
}

/// Icon tile, title, subtitle and a trailing widget (a chevron when it opens something).
class BeautyRow extends StatelessWidget {
  const BeautyRow(
      {super.key, required this.title, this.subtitle, this.icon, this.initial, this.imageUrl, this.trailing, this.onTap});
  final String? imageUrl;
  final String title;
  final String? subtitle;
  final IconData? icon;
  final String? initial;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(beautyRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        child: Row(children: [
          if (icon != null || initial != null) ...[
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              clipBehavior: Clip.antiAlias,
              // People are round, things are rounded squares.
              decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(initial == null ? 14 : 20)),
              child: BeautyAvatar(imageUrl: imageUrl, icon: icon, initial: initial),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              if (subtitle != null) Text(subtitle!, style: t.bodySmall?.copyWith(color: z.muted)),
            ]),
          ),
          if (trailing != null) ...[const SizedBox(width: ZSpace.sm), trailing!] else if (onTap != null) Icon(Icons.chevron_right, color: z.muted),
        ]),
      ),
    );
  }
}

/// The picture when there is one (and it loads), otherwise the icon or the initial.
class BeautyAvatar extends StatelessWidget {
  const BeautyAvatar({super.key, this.imageUrl, this.icon, this.initial});
  final String? imageUrl;
  final IconData? icon;
  final String? initial;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final fallback = Center(
      child: icon != null
          ? Icon(icon, color: color, size: 22)
          : Text(initial ?? '?', style: TextStyle(color: color, fontWeight: FontWeight.w800)),
    );
    final url = imageUrl;
    if (url == null) return fallback;
    return Image.network(url, fit: BoxFit.cover, width: double.infinity, height: double.infinity, errorBuilder: (_, _, _) => fallback);
  }
}

class BeautyNote extends StatelessWidget {
  const BeautyNote(this.text, {super.key, this.icon = Icons.info_outline, this.warning = false});
  final String text;
  final IconData icon;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final fg = warning ? z.pending.fg : z.onPrimaryContainer;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: warning ? z.pending.bg : z.primaryContainer, borderRadius: BorderRadius.circular(16)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: fg, size: 20),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: Text(text, style: TextStyle(color: fg))),
      ]),
    );
  }
}

/// Scrollable list body with the reference paddings and gaps; pull to refresh works even when short.
class BeautyList extends StatelessWidget {
  const BeautyList({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 12, ZSpace.md, ZSpace.md),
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
