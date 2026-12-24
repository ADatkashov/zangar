import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/address_book.dart';
import '../shell/preference_widgets.dart' show settingsHeader;
import '../shell/scope.dart';
import '../shell/support_center.dart';
import '../ui/strings.dart';

/// Delete account (ref 47). There is no deletion endpoint and retention is a legal decision, so the screen files a
/// deletion *request* through the existing support appeals API and says plainly that nothing is deleted yet.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  static const _danger = Color(0xFFD92D20);
  // One id per screen visit: a retry after a lost response cannot file the request twice.
  late final String _requestId = AddressBook.newId();
  bool _understood = false;
  bool _busy = false;
  SupportSend? _result;

  Future<void> _submit() async {
    final message = Strings.of(context)['delMessage'];
    setState(() {
      _busy = true;
      _result = null;
    });
    final result = await ShellScope.of(context).support.send(SupportCategory.other, message, requestId: _requestId);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = result;
    });
  }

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
            _item(c, Icons.credit_card_rounded, s['delPayments']),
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
        if (_result != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(s[_result == SupportSend.limit ? 'delLimit' : 'delFailed'], key: const Key('delete-failed'), style: zHomeText(size: 13, color: _danger)),
          ),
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

  List<Widget> _sent(Strings s, ZHomeColors c) => [
        _card(c, Text(s['delSent'], key: const Key('delete-sent'), style: zHomeText(size: 16, color: c.ink, height: 1.45))),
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
                    children: _result == SupportSend.sent ? _sent(s, c) : _form(s, c),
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
