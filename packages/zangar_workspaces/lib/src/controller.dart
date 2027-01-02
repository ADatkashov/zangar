import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'domain.dart';
import 'membership.dart';

/// Where the choice is kept (the app passes its secure store).
abstract interface class WorkspaceStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

enum WorkspaceStatus { loading, ready }

class Workspace {
  const Workspace(this.domain, this.name);
  final WorkspaceDomain domain;
  final String? name;
}

/// Which domain is open. The first module is the default one: it is opened when the user belongs to none of them
/// (its own onboarding handles newcomers), exactly as an app with a single domain behaves.
class WorkspaceController extends ChangeNotifier {
  WorkspaceController({required this.modules, required this.store, this.grace = const Duration(seconds: 3)})
      : assert(modules.isNotEmpty);

  /// How long the other domains are waited for once one has answered.
  final Duration grace;

  static const storeKey = 'zangar.workspace';

  final List<WorkspaceModule> modules;
  final WorkspaceStore store;

  WorkspaceStatus _status = WorkspaceStatus.loading;
  WorkspaceDomain? _selected;
  Map<WorkspaceDomain, String?> _members = {};
  int _generation = 0;
  bool _disposed = false;
  WorkspaceDomain? _wanted;
  bool _unchecked = false;

  /// The open domain stands in for a default domain that has not answered: it is not saved as the user's choice.
  bool _provisional = false;

  WorkspaceStatus get status => _status;

  /// The default domain said "not a member", no membership is confirmed and another domain did not answer.
  bool get unchecked => _unchecked;

  WorkspaceModule get current => modules.firstWhere((m) => m.domain == _selected, orElse: () => modules.first);

  /// Domains the user belongs to (confirmed now, or confirmed before and not answering now), in module order.
  List<Workspace> get workspaces => [
        for (final m in modules)
          if (_members.containsKey(m.domain)) Workspace(m.domain, _members[m.domain]),
      ];

  bool get canSwitch => _members.length > 1;

  /// A remembered choice opens at once and the memberships are re-checked behind it; without one the answers are awaited.
  Future<void> load() async {
    final generation = ++_generation;
    if (modules.length == 1) return _open(modules.first.domain, {});
    _unchecked = false;
    final remembered = await _read();
    if (generation != _generation) return;
    if (remembered.choice != null && remembered.members.containsKey(remembered.choice)) {
      _open(remembered.choice!, remembered.members);
    } else {
      _status = WorkspaceStatus.loading;
      _notify();
    }
    await _check(generation, remembered);
  }

  /// Re-checks the memberships, e.g. after a membership signal or from the retry button.
  Future<void> refresh() async {
    if (modules.length == 1) return;
    final generation = ++_generation;
    final remembered = await _read();
    if (generation != _generation) return;
    await _check(generation, remembered);
  }

  /// One domain's outage never blocks another: after the first answer the rest get [grace], then they count as
  /// unanswered and are applied again when they do answer.
  Future<void> _check(int generation, ({WorkspaceDomain? choice, Map<WorkspaceDomain, String?> members}) remembered) async {
    final results = List<MembershipResult>.filled(modules.length, MembershipResult.unknown);
    var pending = modules.length;
    final settled = Completer<void>();
    Timer? timer;
    void settle() {
      if (!settled.isCompleted) settled.complete();
    }

    final all = Future.wait([
      for (var i = 0; i < modules.length; i++)
        modules[i].probe.check().catchError((Object _) => MembershipResult.unknown).then((result) {
          results[i] = result;
          if (--pending == 0) {
            settle();
          } else if (!settled.isCompleted) {
            timer ??= Timer(grace, settle);
          }
        }),
    ]);
    await settled.future;
    timer?.cancel();
    if (generation != _generation) return;
    final partial = pending > 0;
    await _apply(results, remembered);
    if (!partial) return;
    await all;
    if (generation != _generation) return;
    await _apply(results, remembered);
  }

  Future<void> _apply(List<MembershipResult> results, ({WorkspaceDomain? choice, Map<WorkspaceDomain, String?> members}) remembered) async {
    final members = <WorkspaceDomain, String?>{};
    var unanswered = false;
    for (var i = 0; i < modules.length; i++) {
      final domain = modules[i].domain;
      switch (results[i].membership) {
        case Membership.member:
          members[domain] = results[i].name ?? remembered.members[domain];
        case Membership.unknown:
          unanswered = true;
          if (remembered.members.containsKey(domain)) members[domain] = remembered.members[domain];
        case Membership.notMember:
          break;
      }
    }
    // Not in the default domain and silence elsewhere: its own screens still open, with a way to check again.
    _unchecked = members.isEmpty && unanswered && results.first.membership == Membership.notMember;
    final choice = members.containsKey(_wanted) ? _wanted : _selected ?? remembered.choice;
    if (members.containsKey(_wanted)) {
      _wanted = null;
      _provisional = false;
    }
    final selected = members.containsKey(choice)
        ? choice!
        : results.first.membership == Membership.notMember && members.isNotEmpty
            ? members.keys.first
            : members.containsKey(modules.first.domain) || members.isEmpty
                ? modules.first.domain
                : members.keys.first;
    if (members.containsKey(choice) && choice != null) {
      // A stand-in stays one until the user picks, or the default domain turns the user down.
      if (choice != _selected || results.first.membership == Membership.notMember) _provisional = false;
    } else {
      _provisional = selected != modules.first.domain && results.first.membership == Membership.unknown;
    }
    _open(selected, members);
    await _write(selected, members);
  }

  Future<void> select(WorkspaceDomain domain) async {
    if (!_members.containsKey(domain) || (domain == _selected && !_provisional)) return;
    _provisional = false;
    _open(domain, _members);
    await _write(domain, _members);
  }

  /// Opens [domain] for a link or a tapped notification: now when the membership is known, otherwise as soon as a
  /// membership check confirms it. A domain the user does not belong to is never opened.
  Future<void> open(WorkspaceDomain domain) async {
    if (_members.containsKey(domain)) return select(domain);
    _wanted = domain;
  }

  /// Sign-out: nothing of the previous account survives.
  Future<void> reset() async {
    _generation++;
    _selected = null;
    _wanted = null;
    _members = {};
    _unchecked = false;
    _provisional = false;
    _status = WorkspaceStatus.loading;
    _notify();
    try {
      await store.delete(storeKey);
    } on Object {
      // A choice that could not be erased is re-validated by the next probe.
    }
  }

  void _open(WorkspaceDomain domain, Map<WorkspaceDomain, String?> members) {
    _selected = domain;
    _members = Map.of(members);
    _status = WorkspaceStatus.ready;
    _notify();
  }

  Future<({WorkspaceDomain? choice, Map<WorkspaceDomain, String?> members})> _read() async {
    try {
      final raw = jsonDecode(await store.read(storeKey) ?? '{}') as Map<String, Object?>;
      final configured = {for (final m in modules) m.domain};
      final members = <WorkspaceDomain, String?>{
        for (final e in (raw['members'] as Map<String, Object?>? ?? const {}).entries)
          if (configured.contains(WorkspaceDomain.of(e.key))) WorkspaceDomain.of(e.key)!: e.value as String?,
      };
      return (choice: WorkspaceDomain.of(raw['choice'] as String?), members: members);
    } on Object {
      return (choice: null, members: <WorkspaceDomain, String?>{});
    }
  }

  Future<void> _write(WorkspaceDomain choice, Map<WorkspaceDomain, String?> members) async {
    try {
      await store.write(
          storeKey,
          jsonEncode({
            'choice': _provisional ? null : choice.id,
            'members': {for (final e in members.entries) e.key.id: e.value},
          }));
    } on Object {
      // Persisting is a convenience; the next launch probes again.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
