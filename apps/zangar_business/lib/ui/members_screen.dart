import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/members_api.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'biz_chrome.dart';
import 'biz_colors.dart';
import 'strings.dart';

/// The company's accounts and their roles, with removal for the roles the server allows (`MEMBERS_MANAGE`).
class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key, required this.members, required this.orders});
  final MembersApi members;

  /// Only for the names of linked specialists; the member contract carries none.
  final OrdersApi orders;

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> with LiveReload<MembersScreen> {
  List<PartnerMember>? _list;
  Map<String, String> _names = const {};
  Object? _error;
  int _generation = 0;
  Future<void> _latest = Future.value();

  /// The member whose removal is being confirmed or sent; every remove control is disabled meanwhile.
  String? _removing;

  /// Confirmed and on its way: only then the row shows progress.
  bool _sending = false;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.membership};

  // A background refresh keeps what is shown when it fails.
  @override
  Future<void> liveReload() => _load(keepOnFailure: true);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool keepOnFailure = false}) => _latest = _read(keepOnFailure);

  Future<void> _read(bool keepOnFailure) async {
    final generation = ++_generation;
    if (_error != null) setState(() => _error = null);
    try {
      final list = await widget.members.members();
      var names = _names;
      try {
        names = {for (final p in await widget.orders.specialists()) p.id: p.name};
      } catch (_) {
        // Names are optional: the list stays usable with account ids.
      }
      if (!mounted || generation != _generation) return;
      setState(() {
        _list = list;
        _names = names;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      // After the user's own action, or once access is refused, never keep a list that may no longer be true.
      final denied = e is OrdersApiException && e.status == 403;
      if (keepOnFailure && !denied && _list != null) return;
      setState(() {
        _list = null;
        _error = e;
      });
    }
  }

  String _title(Strings s, PartnerMember m) =>
      m.specialistId == null ? s['memberNoSpecialist'] : _names[m.specialistId] ?? s['memberNameUnavailable'];

  String _role(Strings s, String role) => switch (role) {
        'OWNER' => s['memberRoleOwner'],
        'MANAGER' => s['memberRoleManager'],
        'STAFF' => s['memberRoleStaff'],
        'VIEWER' => s['memberRoleViewer'],
        _ => role,
      };

  String _shortId(String id) => id.length <= 8 ? id : id.substring(0, 8);

  /// What the server (or the lack of an answer) said, in words that claim no more than we know.
  String _removeError(Strings s, Object e) {
    if (e is! OrdersApiException || e.status >= 500) return s['memberErrUnknown'];
    return switch (e.code) {
      'not_a_partner' => s['memberErrNotPartner'],
      'insufficient_role' => s['memberErrRole'],
      'member_not_found' => s['memberErrNotFound'],
      'self_removal_forbidden' => s['memberErrSelf'],
      'last_owner' => s['memberErrLastOwner'],
      'rate_limited' => s['memberErrRate'],
      _ => e.status == 401 ? s['memberErrSession'] : s['memberErrRefused'],
    };
  }

  Future<void> _remove(PartnerMember m) async {
    if (_removing != null) return;
    setState(() => _removing = m.id);
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('member-remove-dialog'),
        scrollable: true,
        title: Text(s['memberRemoveTitle']),
        content: Text('${_title(s, m)} · ${_role(s, m.role)} · ID ${_shortId(m.id)}\n\n${s['memberRemoveBody']}'),
        actions: [
          TextButton(key: const Key('member-remove-cancel'), onPressed: () => Navigator.pop(dialogContext, false), child: Text(s['cancel'])),
          FilledButton(
            key: const Key('member-remove-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(s['memberRemove']),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      setState(() => _removing = null);
      return;
    }
    setState(() => _sending = true);
    String message;
    try {
      await widget.members.removeMember(m.id);
      message = s['memberRemoved'];
    } catch (e) {
      message = _removeError(s, e);
    }
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(message)));
    await _load();
    // A newer reload may have overtaken that one; the buttons stay disabled until the latest has finished.
    var seen = 0;
    while (mounted && seen != _generation) {
      seen = _generation;
      await _latest;
    }
    if (mounted) {
      setState(() {
        _removing = null;
        _sending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          BizHeader(
            title: s['membersTitle'],
            trailing: [IconButton(key: const Key('members-refresh'), tooltip: s['refresh'], onPressed: _load, icon: const Icon(Icons.refresh))],
          ),
          ..._body(s),
          const SizedBox(height: ZSpace.lg),
        ],
      ),
    );
  }

  List<Widget> _body(Strings s) {
    final error = _error;
    if (error != null) {
      final denied = error is OrdersApiException && error.status == 403;
      return [
        ZErrorState(
          key: const Key('members-error'),
          title: s['membersLoadFailed'],
          message: denied ? s[error.code == 'not_a_partner' ? 'memberErrNotPartner' : 'membersNoAccess'] : s['loadFailedBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        ),
      ];
    }
    final list = _list;
    if (list == null) {
      return [
        const Padding(
          padding: EdgeInsets.all(ZSpace.xl),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (list.isEmpty) {
      return [ZEmptyState(key: const Key('members-empty'), title: s['membersEmpty'])];
    }
    final access = PartnerAccessScope.of(context);
    // Removal is destructive: offered only once the server has said the role holds the permission.
    final canRemove = access.known && access.allows('MEMBERS_MANAGE');
    final self = widget.members.selfId;
    return [for (final m in list) _card(s, m, own: m.id == self, removable: canRemove && m.id != self)];
  }

  Widget _card(Strings s, PartnerMember m, {required bool own, required bool removable}) {
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    String two(int n) => n.toString().padLeft(2, '0');
    final joined = '${two(m.joinedAt.day)}.${two(m.joinedAt.month)}.${m.joinedAt.year}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xs),
      child: ZCard(
        key: Key('member-${m.id}'),
        child: Row(
          children: [
            CircleAvatar(backgroundColor: z.primaryContainer, foregroundColor: z.primary, child: const Icon(Icons.person_outline)),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(own ? '${_title(s, m)} (${s['memberYou']})' : _title(s, m), style: theme.textTheme.titleMedium?.copyWith(color: z.ink)),
                  Text(_role(s, m.role), style: theme.textTheme.bodyMedium?.copyWith(color: z.ink)),
                  Text('${s['memberSince']} $joined · ID ${_shortId(m.id)}', style: theme.textTheme.bodySmall?.copyWith(color: z.muted)),
                ],
              ),
            ),
            if (removable)
              _sending && _removing == m.id
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : IconButton(
                      key: Key('member-remove-${m.id}'),
                      tooltip: s['memberRemove'],
                      color: BizColors.danger,
                      onPressed: _removing == null ? () => _remove(m) : null,
                      icon: const Icon(Icons.person_remove_outlined),
                    ),
          ],
        ),
      ),
    );
  }
}
