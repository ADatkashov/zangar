import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_api.dart';
import '../account/account_scope.dart';
import '../account/reviews_screen.dart' show shortDate;
import '../payments/payment_config.dart';
import '../shell/preference_widgets.dart' show settingsHeader;
import '../ui/ref_colors.dart';
import '../ui/strings.dart';

/// Delete account: files a real deletion request (`/api/v1/me/account-deletion`) after an explicit confirmation.
/// A pending request is shown with its earliest date and can be cancelled.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key, this.api});

  /// Tests pass a fake; the app uses the backend.
  final AccountApi? api;

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  static const _danger = refDanger;
  bool _understood = false;
  bool _busy = false;
  bool _started = false;
  DeletionStatus _status = const DeletionStatus();
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _run((api) => api.deletionStatus(), silent: true);
  }

  Future<void> _run(Future<DeletionStatus> Function(AccountApi) call, {bool silent = false}) async {
    final api = widget.api ?? accountApiOf(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final status = await call(api);
      if (mounted) setState(() => _status = status);
    } on ActiveOrdersException {
      if (mounted) setState(() => _error = 'accDelActiveOrders');
    } on Object {
      // A failed status read leaves the form; submitting is idempotent on the server.
      if (mounted && !silent) setState(() => _error = 'accDelFailed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    final s = Strings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s['accDelConfirmTitle']),
        content: Text(s['accDelConfirmBody']),
        actions: [
          TextButton(key: const Key('delete-dialog-cancel'), onPressed: () => Navigator.of(context).pop(false), child: Text(s['cancel'])),
          FilledButton(key: const Key('delete-dialog-confirm'), style: FilledButton.styleFrom(backgroundColor: _danger, foregroundColor: Colors.white), onPressed: () => Navigator.of(context).pop(true), child: Text(s['delSubmit'])),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run((api) => api.requestDeletion());
  }

  Future<void> _cancelRequest() => _run((api) async {
        await api.cancelDeletion();
        return const DeletionStatus();
      });

  Widget _card(ZHomeColors c, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Material(
          color: c.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: c.cardBorder.withValues(alpha: 0.55))),
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      );

  Widget _item(ZHomeColors c, IconData icon, String label, {bool divider = true}) => Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: c.tile, shape: BoxShape.circle),
              child: Icon(icon, size: 20, color: c.accent),
            ),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: zHomeText(size: 15, color: c.ink, height: 1.3))),
          ]),
        ),
        if (divider) Divider(height: 1, indent: 52, color: c.cardBorder),
      ]);

  Widget _question(Strings s, ZHomeColors c) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: _danger.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(18)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(radius: 28, backgroundColor: _danger.withValues(alpha: 0.12), child: const Icon(Icons.delete_outline_rounded, size: 30, color: _danger)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s['delQuestion'], style: zHomeText(size: 18, weight: FontWeight.w800, color: c.ink, height: 1.3)),
              const SizedBox(height: 6),
              Text(s['delBody'], style: zHomeText(size: 14, color: c.hint, height: 1.4)),
            ]),
          ),
        ]),
      );

  List<Widget> _form(Strings s, ZHomeColors c) => [
        _question(s, c),
        _card(
          c,
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _item(c, Icons.person_outline_rounded, s['delProfile']),
            _item(c, Icons.layers_outlined, s['delHistory']),
            PaymentConfigBuilder(
              api: paymentsApiOf(context),
              builder: (context, config) => config.savedCards ? _item(c, Icons.credit_card_rounded, s['delPayments']) : const SizedBox.shrink(),
            ),
            _item(c, Icons.notifications_none_rounded, s['delSettings'], divider: false),
            const SizedBox(height: 8),
            Text(s['delKeep'], style: zHomeText(size: 13, color: c.hint, height: 1.4)),
          ]),
        ),
        _card(
          c,
          CheckboxListTile(
            key: const Key('delete-understand'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _understood,
            onChanged: (v) => setState(() => _understood = v ?? false),
            title: Text(s['delUnderstand'], style: zHomeText(size: 14, color: c.ink, height: 1.35)),
          ),
        ),
        if (_error != null) _errorText(s),
        FilledButton.icon(
          key: const Key('delete-submit'),
          style: FilledButton.styleFrom(backgroundColor: _danger, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(52), shape: const StadiumBorder()),
          onPressed: _understood && !_busy ? _submit : null,
          icon: const Icon(Icons.delete_outline_rounded),
          label: Text(s['delSubmit'], textAlign: TextAlign.center),
        ),
        const SizedBox(height: 8),
        TextButton(
          key: const Key('delete-cancel'),
          style: TextButton.styleFrom(backgroundColor: c.tile, foregroundColor: c.accent, minimumSize: const Size.fromHeight(52), shape: const StadiumBorder()),
          onPressed: () => Navigator.of(context).maybePop(),
          child: Text(s['delCancel']),
        ),
      ];

  Widget _errorText(Strings s) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(s[_error!], key: const Key('delete-failed'), style: zHomeText(size: 13, color: _danger)),
      );

  List<Widget> _pending(Strings s, ZHomeColors c) => [
        _card(c, Text(s['accDelPending'].replaceFirst('{date}', shortDate(_status.scheduledFor!)), key: const Key('delete-sent'), style: zHomeText(size: 16, color: c.ink, height: 1.45))),
        if (_error != null) _errorText(s),
        OutlinedButton(
          key: const Key('delete-cancel-request'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: const StadiumBorder()),
          onPressed: _busy ? null : _cancelRequest,
          child: Text(s['accDelCancelRequest']),
        ),
        const SizedBox(height: 8),
        FilledButton(
          key: const Key('delete-done'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: const StadiumBorder()),
          onPressed: () => Navigator.of(context).maybePop(),
          child: Text(s['delDone']),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(
              builder: (context) => Column(children: [
                settingsHeader(context, s['delTitle']),
                Expanded(
                  child: ListView(
                    key: const Key('delete-account'),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: _status.pending ? _pending(s, c) : _form(s, c),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
