import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/profile_sheets.dart' show confirmProfileSignOut;
import '../ui/pro_kit.dart' show ProKit;
import '../ui/strings.dart' show formatDayLong, weekdayShort;
import 'strings.dart';

/// Sign-out for the screens of an account the server refuses: their profile tab, with its sign-out, cannot load.
class BeautySignOutScope extends InheritedWidget {
  const BeautySignOutScope({super.key, required this.onSignOut, required super.child});
  final VoidCallback onSignOut;

  static const _blocked = {'specialist_deactivated', 'account_restricted'};

  Widget _offer(BuildContext context, Widget state) => Column(
    children: [
      Expanded(child: state),
      SafeArea(
        top: false,
        child: TextButton(
          key: const Key('beauty-blocked-sign-out'),
          onPressed: () async {
            if (await confirmProfileSignOut(context)) onSignOut();
          },
          child: Text(BeautyStrings.of(context)['signOut']),
        ),
      ),
    ],
  );

  @override
  bool updateShouldNotify(BeautySignOutScope old) => old.onSignOut != onSignOut;
}

/// Both answers, or the first failure itself: a bare `.wait` wraps it, and offline or a refusal then reads as
/// an invalid response.
Future<(A, B)> beautyBoth<A, B>(Future<A> a, Future<B> b) async {
  try {
    return await (a, b).wait;
  } on ParallelWaitError<(A?, B?), (AsyncError?, AsyncError?)> catch (e) {
    final first = e.errors.$1 ?? e.errors.$2!;
    Error.throwWithStackTrace(first.error, first.stackTrace);
  }
}

/// Loads once and shows skeleton, error or offline. [changes] re-reads silently, keeping the last data.
class BeautyLoad<T> extends StatefulWidget {
  const BeautyLoad({super.key, required this.load, required this.builder, this.changes, this.header});
  final Future<T> Function() load;
  final Listenable? changes;

  /// Kept above the skeleton and error states of a screen whose own header comes with the data.
  final Widget? header;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<BeautyLoad<T>> createState() => _BeautyLoadState<T>();
}

class _BeautyLoadState<T> extends State<BeautyLoad<T>> {
  T? _data;
  BeautyException? _error;
  bool _loading = false;
  int _generation = 0;
  Future<void>? _latest;

  @override
  void initState() {
    super.initState();
    widget.changes?.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    widget.changes?.removeListener(_reload);
    super.dispose();
  }

  /// Completes once the newest read has been applied, also when a later one overtook this one.
  Future<void> _reload() => _latest = _read(++_generation);

  Future<void> _read(int generation) async {
    if (_data == null) setState(() => _loading = true);
    try {
      final data = await widget.load();
      if (!mounted) return;
      if (generation != _generation) return await _latest;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      if (generation != _generation) return await _latest;
      setState(() {
        _error = e is BeautyException ? e : const BeautyException('invalid_response');
        _loading = false;
      });
      if (_data != null) showBeautyError(context, _error!);
    }
  }

  Widget _framed(Widget state) => widget.header == null
      ? state
      : Column(
          children: [
            widget.header!,
            Expanded(child: state),
          ],
        );

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final data = _data;
    if (data != null) return RefreshIndicator(onRefresh: _reload, child: widget.builder(context, data, _reload));
    return _framed(_pending(context, s));
  }

  Widget _pending(BuildContext context, BeautyStrings s) {
    final error = _error;
    if (error != null && !_loading) {
      if (error.offline) {
        return ZOfflineState(title: s['offlineTitle'], message: s['offlineBody'], retryLabel: s['retry'], onRetry: _reload);
      }
      final state = ZErrorState(title: s['errorTitle'], message: s.error(error.code), retryLabel: s['retry'], onRetry: _reload);
      final signOut = context.dependOnInheritedWidgetOfExactType<BeautySignOutScope>();
      return signOut != null && BeautySignOutScope._blocked.contains(error.code) ? signOut._offer(context, state) : state;
    }
    return ListView(
      key: const Key('beauty-loading'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: const [
        ZSkeleton(height: 88),
        SizedBox(height: ZSpace.sm),
        ZSkeleton(height: 88),
      ],
    );
  }
}

void showBeautyError(BuildContext context, BeautyException e) =>
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(BeautyStrings.of(context).error(e.offline ? 'offline' : e.code))));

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

/// A scrolling column with the reference paddings; always scrollable so pull to refresh works.
class BeautyList extends StatelessWidget {
  const BeautyList({super.key, required this.children, this.padding = const EdgeInsets.fromLTRB(17, 4, 17, 24)});
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) =>
      ListView(physics: const AlwaysScrollableScrollPhysics(), padding: padding, children: children);
}

/// Soft tints of a visit status, shared by chips and calendar blocks.
ZStatusColors visitColors(BuildContext context, String status) {
  final z = ZangarColors.of(context);
  return switch (status) {
    'assigned' || 'pending' || 'confirmed' => z.pending,
    'accepted' || 'in_progress' => z.confirmed,
    'cancelled' || 'declined' || 'no_show' => ZStatusColors(fg: z.danger, bg: z.danger.withValues(alpha: .14)),
    _ => z.neutral,
  };
}

String clock(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

DateTime dateOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Monday of the week of [d].
DateTime weekStart(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// «Пн, 28 декабря».
String dayLabel(String lang, DateTime d) => '${weekdayShort(lang, d.weekday)}, ${formatDayLong(lang, d)}';

String price(BeautyStrings s, bool from, int tenge) =>
    from ? '${s['from']} ${ProKit.money(tenge)}' : ProKit.money(tenge);

/// Visits the specialist still has to do or has done, sorted by start (the server already sends them so).
List<Appointment> visitsOn(List<Appointment> all, DateTime day) => [
  for (final a in all)
    if (dateOf(a.start) == day) a,
];

/// Bumped to make the open Beauty screens read the server again.
class BeautyChanges extends ChangeNotifier {
  void bump() => notifyListeners();
}

/// «Айгерим С.» -> «АС».
String initials(String name) =>
    name.trim().split(RegExp(r'\s+')).take(2).map((w) => w.isEmpty ? '' : w.substring(0, 1).toUpperCase()).join();

/// A visit the salon has marked paid.
bool isPaid(Appointment v) => v.status == 'completed' && v.paymentStatus == 'succeeded';

int paidSum(Iterable<Appointment> visits) => visits.where(isPaid).fold(0, (sum, v) => sum + v.payable);
