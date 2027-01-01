import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';

/// Localized text key of a refused or failed Beauty request.
String beautyErrorKey(Object error) {
  if (error is! BeautyException) return 'beautyErrGeneric';
  if (error.offline) return 'beautyErrOffline';
  return switch (error.code) {
    'forbidden' || 'http_403' => 'beautyErrForbidden',
    'client_not_found' => 'beautyErrClientNotFound',
    'operator_subject' => 'beautyErrOperatorSubject',
    'partner_member_exists' => 'beautyErrMemberExists',
    'invalid_timezone' => 'beautyErrTimezone',
    'invalid_partner_location' => 'beautyErrLocation',
    'validation_failed' => 'beautyErrValidation',
    'operator_exists' => 'beautyErrOperatorExists',
    'self_change_forbidden' => 'beautyErrSelf',
    'bootstrap_subject' => 'beautyErrBootstrap',
    'last_super_admin' => 'beautyErrLastAdmin',
    _ => 'beautyErrGeneric',
  };
}

/// A failed load: reason and Retry (no Retry where the operator simply may not).
class BeautyFailure extends StatelessWidget {
  const BeautyFailure({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final key = beautyErrorKey(error);
    final denied = key == 'beautyErrForbidden';
    return ZStateView(
      key: const Key('beauty-load-error'),
      icon: denied ? Icons.lock_outline : (key == 'beautyErrOffline' ? Icons.cloud_off_outlined : Icons.error_outline),
      title: s[key],
      message: s['beautyErrNote'],
      actionLabel: denied ? null : s['retry'],
      onAction: denied ? null : onRetry,
    );
  }
}

/// Loads once per [version] and shows loading, failure or the data. [builder] gets a reload callback.
class BeautyLoad<T> extends StatefulWidget {
  const BeautyLoad({super.key, required this.load, required this.builder, this.version});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, VoidCallback reload) builder;
  final Object? version;

  @override
  State<BeautyLoad<T>> createState() => _BeautyLoadState<T>();
}

class _BeautyLoadState<T> extends State<BeautyLoad<T>> {
  late Future<T> _future = widget.load();

  @override
  void didUpdateWidget(BeautyLoad<T> old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version) _future = widget.load();
  }

  void _reload() => setState(() {
        _future = widget.load();
      });

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator(key: Key('beauty-loading')));
          }
          if (snapshot.hasError) return BeautyFailure(error: snapshot.error!, onRetry: _reload);
          return widget.builder(context, snapshot.data as T, _reload);
        },
      );
}

/// A server-paged list: rows, "1–20 of 28" and previous/next. Give it a new [version] when a filter changes.
class BeautyPaged<T> extends StatefulWidget {
  const BeautyPaged({
    super.key,
    required this.fetch,
    required this.row,
    required this.emptyText,
    this.version,
    this.header,
    this.pageSize = 20,
    this.cards = false,
  });

  final Future<BeautyPageOf<T>> Function(int page, int size) fetch;
  final Widget Function(BuildContext context, T item, VoidCallback reload) row;
  final String emptyText;
  final Object? version;

  /// Column titles of the wide table; phones show the rows as cards without it.
  final Widget? header;
  final int pageSize;

  /// Each row is a card of its own (the V2 list) instead of a line of one table card.
  final bool cards;

  @override
  State<BeautyPaged<T>> createState() => _BeautyPagedState<T>();
}

class _BeautyPagedState<T> extends State<BeautyPaged<T>> {
  int _page = 0;

  @override
  void didUpdateWidget(BeautyPaged<T> old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version) _page = 0;
  }

  @override
  Widget build(BuildContext context) => BeautyLoad<BeautyPageOf<T>>(
        version: (widget.version, _page),
        load: () => widget.fetch(_page, widget.pageSize),
        builder: (context, data, reload) {
          if (data.total == 0) {
            return ZStateView(key: const Key('beauty-empty'), icon: Icons.inbox_outlined, title: widget.emptyText);
          }
          final s = Strings.of(context);
          final from = _page * widget.pageSize + 1;
          final pager = Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '$from–${from + data.items.length - 1} ${s['beautyOf']} ${data.total}',
                    key: const Key('beauty-range'),
                    style: mutedStyle(context),
                  ),
                ),
                IconButton(
                  key: const Key('beauty-prev'),
                  tooltip: s['beautyPrev'],
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _page == 0 ? null : () => setState(() => _page--),
                ),
                IconButton(
                  key: const Key('beauty-next'),
                  tooltip: s['beautyNext'],
                  icon: const Icon(Icons.chevron_right),
                  onPressed: data.hasNext ? () => setState(() => _page++) : null,
                ),
              ],
            ),
          );
          return ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              if (widget.cards) ...[
                for (final item in data.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: ZSpace.sm),
                    child: ZCard(padding: EdgeInsets.zero, child: widget.row(context, item, reload)),
                  ),
                pager,
              ] else
                ZCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.header != null && isWideTable(context)) ...[widget.header!, const Divider(height: 1)],
                      for (final (i, item) in data.items.indexed) ...[
                        if (i > 0) const Divider(height: 1),
                        widget.row(context, item, reload),
                      ],
                      const Divider(height: 1),
                      pager,
                    ],
                  ),
                ),
            ],
          );
        },
      );
}

/// The V2 list item: soft icon tile, bold title, muted line and a trailing pill or chevron.
class BeautyItem extends StatelessWidget {
  const BeautyItem({super.key, required this.icon, required this.title, required this.subtitle, this.trailing, this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(ZSpace.radiusLarge),
      child: Padding(
        padding: const EdgeInsets.all(ZSpace.md),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(color: z.primaryContainer, borderRadius: BorderRadius.circular(ZSpace.radius)),
              child: Icon(icon, size: 21, color: z.onPrimaryContainer),
            ),
            const SizedBox(width: ZSpace.md),
            Expanded(child: TwoLine(title, subtitle, bold: true)),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// Tables need room for their columns; below this width a row becomes a card-like block.
bool isWideTable(BuildContext context) => MediaQuery.sizeOf(context).width >= 1100;

TextStyle? mutedStyle(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted);

/// One table row: columns on a wide screen, a stacked block otherwise. The first cell is the title.
class BeautyRow extends StatelessWidget {
  const BeautyRow({super.key, required this.cells, required this.flex, this.onTap, this.trailing});
  final List<Widget> cells;
  final List<int> flex;
  final VoidCallback? onTap;

  /// Status or action kept at the end of the row in both layouts.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final wide = isWideTable(context);
    final content = wide
        ? Row(
            children: [
              for (final (i, cell) in cells.indexed)
                Expanded(
                  flex: flex[i],
                  child: Padding(padding: const EdgeInsets.only(right: ZSpace.sm), child: cell),
                ),
              if (trailing != null) Expanded(flex: flex.last, child: Align(alignment: Alignment.centerLeft, child: trailing)),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final cell in cells) Padding(padding: const EdgeInsets.only(bottom: ZSpace.xs), child: cell),
              ?trailing,
            ],
          );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
        child: content,
      ),
    );
  }
}

/// Column titles matching [BeautyRow] with the same [flex]; the last flex is the status column.
class BeautyTableHeader extends StatelessWidget {
  const BeautyTableHeader({super.key, required this.titles, required this.flex});
  final List<String> titles;
  final List<int> flex;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
        child: Row(
          children: [
            for (final (i, title) in titles.indexed)
              Expanded(flex: flex[i], child: Text(title, style: mutedStyle(context)?.copyWith(fontWeight: FontWeight.w600))),
          ],
        ),
      );
}

/// Title with a muted second line, the first cell of most rows.
class TwoLine extends StatelessWidget {
  const TwoLine(this.title, this.subtitle, {super.key, this.bold = false});
  final String title;
  final String subtitle;
  final bool bold;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: bold ? const TextStyle(fontWeight: FontWeight.w700) : null),
          if (subtitle.isNotEmpty) Text(subtitle, style: mutedStyle(context)),
        ],
      );
}

/// The dot pill of the references, on the design system's status colours.
class BeautyPill extends StatelessWidget {
  const BeautyPill(this.label, this.kind, {super.key});
  final String label;
  final ZStatusKind kind;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final (Color fg, Color bg) = switch (kind) {
      ZStatusKind.success => (z.success.fg, z.success.bg),
      ZStatusKind.pending => (z.pending.fg, z.pending.bg),
      ZStatusKind.confirmed => (z.confirmed.fg, z.confirmed.bg),
      ZStatusKind.neutral || ZStatusKind.declined => (z.neutral.fg, z.neutral.bg),
      ZStatusKind.danger => (z.danger, z.danger.withValues(alpha: 0.12)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: ZSpace.xs),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 7, color: fg),
          const SizedBox(width: 6),
          Flexible(child: Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: fg, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}

/// Appointment status as a pill; an unknown wire status is shown as is rather than hidden.
class BeautyStatusPill extends StatelessWidget {
  const BeautyStatusPill(this.status, {super.key});
  final String status;

  static const values = [
    'pending', 'confirmed', 'declined', 'assigned', 'accepted', 'in_progress', 'completed', 'cancelled', 'no_show',
  ];

  @override
  Widget build(BuildContext context) => BeautyPill(
        beautyStatusLabel(Strings.of(context), status),
        switch (status) {
          'pending' => ZStatusKind.pending,
          'confirmed' || 'assigned' || 'accepted' || 'in_progress' => ZStatusKind.confirmed,
          'completed' => ZStatusKind.success,
          'declined' || 'no_show' => ZStatusKind.danger,
          _ => ZStatusKind.neutral,
        },
      );
}

String beautyStatusLabel(Strings s, String status) =>
    BeautyStatusPill.values.contains(status) ? s['beautyStatus_$status'] : status;

/// "28.12, 16:00" of a city wall clock.
String visitTime(DateTime t) {
  String two(int n) => '$n'.padLeft(2, '0');
  return '${two(t.day)}.${two(t.month)}, ${two(t.hour)}:${two(t.minute)}';
}

/// Asks for a reason; returns it, or null when the operator gave up. A [required] reason cannot be left empty.
Future<String?> askReason(BuildContext context, {required String title, required bool required}) =>
    showDialog<String>(context: context, builder: (_) => _ReasonDialog(title: title, required: required));

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.title, required this.required});
  final String title;
  final bool required;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final empty = widget.required && _text.text.trim().isEmpty;
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const Key('beauty-reason'),
        controller: _text,
        autofocus: true,
        maxLength: 500,
        maxLines: 3,
        decoration: InputDecoration(labelText: s[widget.required ? 'beautyReason' : 'beautyReasonOptional']),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['cancel'])),
        FilledButton(
          key: const Key('beauty-reason-ok'),
          onPressed: empty ? null : () => Navigator.of(context).pop(_text.text.trim()),
          child: Text(s['beautyConfirm']),
        ),
      ],
    );
  }
}

/// Runs a write and reports a refusal in a snack bar. Returns whether it succeeded.
Future<bool> runBeauty(BuildContext context, Future<void> Function() action) async {
  final s = Strings.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    return true;
  } on BeautyException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(s[beautyErrorKey(e)])));
    return false;
  }
}
