import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_api.dart';
import '../account/account_scope.dart';
import '../account/reviews_screen.dart' show shortDate;
import '../account/account_widgets.dart';
import '../payments/payment_config.dart';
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
      builder: (context) => AccountTheme(builder: (context) => AlertDialog(
        title: Text(s['accDelConfirmTitle']),
        content: Text(s['accDelConfirmBody']),
        actions: [
          TextButton(key: const Key('delete-dialog-cancel'), onPressed: () => Navigator.of(context).pop(false), child: Text(s['cancel'])),
          FilledButton(key: const Key('delete-dialog-confirm'), style: FilledButton.styleFrom(backgroundColor: ZV31.of(context).dangerBg, foregroundColor: ZV31.of(context).dangerFg), onPressed: () => Navigator.of(context).pop(true), child: Text(s['delSubmit'])),
        ],
      )),
    );
    if (ok != true || !mounted) return;
    await _run((api) => api.requestDeletion());
  }

  Future<void> _cancelRequest() => _run((api) async {
        await api.cancelDeletion();
        return const DeletionStatus();
      });

  Widget _form(Strings s) => AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        final muted = ZV31Text.body.copyWith(color: z.inkMuted);
        // The list of what goes reads as one sentence; saved cards are named only when the app can save them.
        String sentence(bool cards) {
          final items = [s['delProfile'], s['delHistory'], if (cards) s['delPayments'], s['delSettings']];
          return '${s['delBody']} ${items.map((i) => i[0].toLowerCase() + i.substring(1)).join(', ')}.';
        }

        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s['delQuestion'], style: ZV31Text.title.copyWith(color: z.ink)),
          const SizedBox(height: 10),
          PaymentConfigBuilder(api: paymentsApiOf(context), builder: (context, config) => Text(sentence(config.savedCards), style: muted)),
          const SizedBox(height: 10),
          Text(s['delKeep'], style: muted),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => setState(() => _understood = !_understood),
            child: Row(children: [
              Checkbox(key: const Key('delete-understand'), value: _understood, onChanged: (v) => setState(() => _understood = v ?? false), semanticLabel: s['delUnderstand']),
              const SizedBox(width: 8),
              Expanded(child: ExcludeSemantics(child: Text(s['delUnderstand'], style: ZV31Text.body.copyWith(color: z.ink)))),
            ]),
          ),
          if (_error != null) _errorText(s, z),
        ]);
      });

  Widget _errorText(Strings s, ZV31 z) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(s[_error!], key: const Key('delete-failed'), style: ZV31Text.caption.copyWith(color: z.dangerFg)),
      );

  Widget _pending(Strings s) => AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(s['accDelPending'].replaceFirst('{date}', shortDate(_status.scheduledFor!)), key: const Key('delete-sent'), style: ZV31Text.body.copyWith(color: z.ink)))),
          if (_error != null) _errorText(s, z),
        ]);
      });

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final pending = _status.scheduledFor != null;
    void close() => Navigator.of(context).maybePop();
    return AccountPage(
      listKey: const Key('delete-account'),
      title: s['delTitle'],
      backLabel: s['detailsBack'],
      footer: AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: pending
            ? [
                OutlinedButton(key: const Key('delete-cancel-request'), onPressed: _busy ? null : _cancelRequest, child: Text(s['accDelCancelRequest'])),
                const SizedBox(height: 8),
                FilledButton(key: const Key('delete-done'), onPressed: close, child: Text(s['delDone'])),
              ]
            : [
                FilledButton(
                  key: const Key('delete-submit'),
                  style: FilledButton.styleFrom(backgroundColor: z.dangerBg, foregroundColor: z.dangerFg),
                  onPressed: _understood && !_busy ? _submit : null,
                  child: Text(s['delSubmit'], textAlign: TextAlign.center),
                ),
                const SizedBox(height: 8),
                TextButton(key: const Key('delete-cancel'), onPressed: close, child: Text(s['delCancel'])),
              ]);
      }),
      children: [pending ? _pending(s) : _form(s)],
    );
  }
}
