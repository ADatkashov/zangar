import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../booking/booking_transport.dart' show BookingApiException;
import '../service_details/share.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'growth_api.dart';
import 'code_input.dart';

/// The profile row of the referral program. It appears only after the server answered with the customer's code, so a
/// switched-off program (`404 feature_disabled`), an offline start or a backend without the contract shows no dead row.
class ReferralEntry extends StatefulWidget {
  const ReferralEntry({super.key, required this.api});
  final GrowthApi api;

  @override
  State<ReferralEntry> createState() => _ReferralEntryState();
}

class _ReferralEntryState extends State<ReferralEntry> {
  bool _available = false;

  @override
  void initState() {
    super.initState();
    unawaited(_probe());
  }

  Future<void> _probe() async {
    try {
      await widget.api.myReferral();
      if (mounted) setState(() => _available = true);
    } on Object {
      // no row: see the class comment
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_available) return const SizedBox.shrink();
    final s = Strings.of(context);
    return Padding(
      padding: EdgeInsets.only(top: accountPx(context, 20)),
      child: AccountCard(children: [
        AccountRow(
          key: const Key('menu-referral'),
          icon: Icons.group_add_outlined,
          label: s['mktRefTitle'],
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReferralScreen(api: widget.api))),
        ),
      ]),
    );
  }
}

/// Own referral code, its honest status and terms, and the field for a friend's code. There is no owner reference for
/// this screen: it uses the profile vocabulary (account header and cards). Rewards are shown only as the server's terms;
/// they are never paid out as money and discounts are not yet applied to payments.
class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key, required this.api, this.share});
  final GrowthApi api;
  final ShareText? share;

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  final _friend = TextEditingController();
  MyReferral? _data;
  Object? _loadError;
  // Set once the server accepted a friend's code, so a failed reload does not look like a failed attach.
  bool _attachedNow = false;
  Object? _attachError;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _friend.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loadError != null) setState(() => _loadError = null);
    try {
      final data = await widget.api.myReferral();
      if (mounted) setState(() => _data = data);
    } on Object catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  Future<void> _attach() async {
    final code = _friend.text.trim();
    if (code.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _attachError = null;
    });
    try {
      await widget.api.attachReferral(code);
      if (mounted) setState(() => _attachedNow = true);
      unawaited(widget.api.attributionTouch('referral', 'code').catchError((Object _) {}));
      await _load();
    } on Object catch (e) {
      if (mounted) setState(() => _attachError = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(Strings s, String code) async {
    try {
      // Only the code: no reward promise and no link (there is no public referral link).
      await shareFrom(context, widget.share, s['mktRefShareText'].replaceAll('{c}', code), s['mktRefTitle']);
    } on Object {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['mktRefShareFailed'])));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    double p(double v) => accountPx(context, v);
    final d = _data;
    TextStyle body([Color? color]) => zHomeText(size: p(29), color: color ?? c.hint, height: 1.4);
    TextStyle strong(double size) => zHomeText(size: p(size), weight: FontWeight.w800, color: c.ink, height: 1.25);
    Widget card(Key key, List<Widget> children) => Padding(
          key: key,
          padding: EdgeInsets.only(bottom: p(24)),
          child: Material(
            color: accountCardColor(context),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(p(36)), side: BorderSide(color: c.cardBorder)),
            child: Padding(padding: EdgeInsets.all(p(34)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
          ),
        );

    final List<Widget> content;
    if (d == null && _loadError != null) {
      final off = _loadError is BookingApiException && (_loadError! as BookingApiException).code == 'feature_disabled';
      content = [
        card(Key(off ? 'referral-off' : 'referral-error'), [
          Icon(off ? Icons.info_outline_rounded : Icons.cloud_off_rounded, size: p(96), color: c.hint),
          SizedBox(height: p(20)),
          Text(off ? s['mktErr_feature_disabled'] : s['mktRefLoadFailed'], textAlign: TextAlign.center, style: strong(34)),
          if (!off) ...[SizedBox(height: p(24)), FilledButton(key: const Key('referral-retry'), onPressed: _load, child: Text(s['retry']))],
        ]),
      ];
    } else if (d == null) {
      content = [Padding(padding: EdgeInsets.all(p(80)), child: Center(key: const Key('referral-loading'), child: CircularProgressIndicator(semanticsLabel: s['mktChecking'])))];
    } else {
      final terms = [
        if (d.referrerRewardTenge > 0) s['mktRefTermYou'].replaceAll('{a}', formatPrice(d.referrerRewardTenge)),
        if (d.refereeRewardTenge > 0) s['mktRefTermFriend'].replaceAll('{a}', formatPrice(d.refereeRewardTenge)),
        if (d.minOrderTenge > 0) s['mktRefTermMin'].replaceAll('{a}', formatPrice(d.minOrderTenge)),
        s['mktRefTermDays'].replaceAll('{n}', '${d.rewardValidDays}'),
        s['mktRefTermCap'].replaceAll('{n}', '${d.maxRewarded}'),
      ];
      content = [
        card(const Key('referral-code-card'), [
          Text(s['mktRefYourCode'], textAlign: TextAlign.center, style: body()),
          SizedBox(height: p(8)),
          SelectableText(d.code, key: const Key('referral-code'), textAlign: TextAlign.center, style: zHomeText(size: p(72), weight: FontWeight.w800, color: c.accent, height: 1.2)),
          SizedBox(height: p(24)),
          FilledButton.icon(key: const Key('referral-share'), onPressed: () => _share(s, d.code), icon: const Icon(Icons.ios_share_rounded), label: Text(s['mktRefShare'])),
          SizedBox(height: p(8)),
          TextButton.icon(key: const Key('referral-copy'), onPressed: () => ZClipboard.copy(context, d.code, message: s['mktRefCopied']), icon: const Icon(Icons.copy_rounded), label: Text(s['mktRefCopy'])),
        ]),
        card(const Key('referral-status-card'), [
          Text(s['mktRefStatus'], style: strong(34)),
          SizedBox(height: p(12)),
          Text(s['mktRefAttached'].replaceAll('{n}', '${d.attached}'), key: const Key('referral-attached'), style: body(c.ink)),
          Text(s['mktRefRewarded'].replaceAll('{n}', '${d.rewarded}'), key: const Key('referral-rewarded'), style: body(c.ink)),
        ]),
        card(const Key('referral-terms-card'), [
          Text(s['mktRefTerms'], style: strong(34)),
          SizedBox(height: p(12)),
          Text(s['mktRefHow'], style: body(c.ink)),
          for (final line in terms) Padding(padding: EdgeInsets.only(top: p(10)), child: Text('• $line', style: body(c.ink))),
          SizedBox(height: p(18)),
          Text(s['mktRefNotApplied'], key: const Key('referral-not-applied'), style: body()),
        ]),
        card(const Key('referral-friend-card'), [
          Text(s['mktRefFriendTitle'], style: strong(34)),
          SizedBox(height: p(12)),
          if (d.attachedToReferrer || _attachedNow)
            Text(s['mktRefFriendApplied'], key: const Key('referral-friend-applied'), style: body(c.ink))
          else ...[
            Text(s['mktRefFriendHint'], style: body()),
            SizedBox(height: p(18)),
            TextField(
              key: const Key('referral-friend-field'),
              controller: _friend,
              onChanged: (_) => setState(() => _attachError = null),
              onSubmitted: (_) => _attach(),
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [...codeInputFormatters, LengthLimitingTextInputFormatter(16)],
              decoration: InputDecoration(labelText: s['mktRefFriendField']),
            ),
            SizedBox(height: p(18)),
            OutlinedButton(
              key: const Key('referral-friend-apply'),
              onPressed: _busy || _friend.text.trim().isEmpty ? null : _attach,
              child: _busy ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, semanticsLabel: s['mktChecking'])) : Text(s['mktRefFriendApply']),
            ),
            if (_attachError != null)
              Padding(
                padding: EdgeInsets.only(top: p(14)),
                child: Semantics(liveRegion: true, child: Text(codeErrorText(s, _attachError!), key: const Key('referral-friend-error'), style: body(Theme.of(context).colorScheme.error))),
              ),
          ],
        ]),
      ];
    }
    return AccountPage(title: s['mktRefTitle'], backLabel: s['detailsBack'], listKey: const Key('referral-screen'), children: content);
  }
}
