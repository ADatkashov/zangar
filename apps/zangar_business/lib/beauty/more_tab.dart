import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import '../shell/app_settings.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'hours_screen.dart';
import 'media/beauty_media.dart';
import 'money/analytics_screen.dart';
import 'money/finance_screen.dart';
import 'money/money_model.dart';
import 'promo/promo_screen.dart';
import 'reviews_screen.dart';
import 'salon_screen.dart';
import 'services_screen.dart';
import 'settings_screen.dart';

class MoreTab extends StatelessWidget {
  const MoreTab({super.key, required this.api, required this.settings, required this.onSignOut, this.media = const BeautyMedia(),
      this.push, this.actions = const []});
  final List<Widget> actions;
  final BeautyMedia media;
  final PushService? push;
  final BeautyApi api;
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    void open(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    Widget menu(String key, ZV31Glyph icon, Widget screen, {String? note}) => ZV31ListRow(
        key: Key('more-$key'), icon: icon, title: s[key], subtitle: note == null ? null : s[note], onTap: () => open(screen));
    return BeautyPage(
      title: s['navProfile'],
      actions: [
        ZV31IconButton(
          key: const Key('more-settings'),
          glyph: ZV31Glyph.settings,
          label: s['settings'],
          onPressed: () => open(SettingsScreen(settings: settings, onSignOut: onSignOut, push: push, api: api)),
        ),
        ...actions,
      ],
      // A short menu is built whole, so every row is there to find.
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          // A salon that fails to load still leaves the menu and settings usable.
          _SalonCard(api: api),
          _Money(api: api, open: () => open(FinanceScreen(api: api))),
          SalonDivided([
            menu('services', ZV31Glyph.scissors, ServicesScreen(api: api), note: 'mServices'),
            menu('salon', ZV31Glyph.store, SalonScreen(api: api, media: media), note: 'mSalon'),
            menu('hours', ZV31Glyph.clock, HoursScreen(api: api)),
            menu('finance', ZV31Glyph.wallet, FinanceScreen(api: api), note: 'mFinance'),
            menu('analytics', ZV31Glyph.chart, AnalyticsScreen(api: api), note: 'mAnalytics'),
            menu('reviews', ZV31Glyph.starOutline, ReviewsScreen(api: api)),
            // Not on BZ-V3-171: kept by the owner's separate marketing decision.
            menu('promos', ZV31Glyph.gift, PromoScreen(api: api), note: 'mPromos'),
          ]),
        ]),
      ),
    );
  }
}

class _SalonCard extends StatefulWidget {
  const _SalonCard({required this.api});
  final BeautyApi api;

  @override
  State<_SalonCard> createState() => _SalonCardState();
}

class _SalonCardState extends State<_SalonCard> {
  late final Future<Salon?> _salon = widget.api.salon().then<Salon?>((s) => s).catchError((Object _) => null);

  @override
  Widget build(BuildContext context) => FutureBuilder<Salon?>(
        future: _salon,
        builder: (context, snapshot) {
          final salon = snapshot.data;
          if (salon == null) return const SizedBox.shrink();
          return ZV31ListRow(
            leading: SalonPerson(salon.name, photoUrl: salon.logoUrl),
            title: salon.name,
            subtitle: '${cityName(BeautyStrings.of(context), salon.city)} · Beauty',
            showChevron: false,
          );
        },
      );
}

/// This month's money: claims to check and what the salon confirmed. Hidden while it cannot be read.
class _Money extends StatefulWidget {
  const _Money({required this.api, required this.open});
  final BeautyApi api;
  final VoidCallback open;

  @override
  State<_Money> createState() => _MoneyState();
}

class _MoneyState extends State<_Money> {
  late final Future<MoneyStats?> _stats = _load();

  Future<MoneyStats?> _load() async {
    final month = periodRange(Period.month, CityTime.now());
    try {
      return MoneyStats((await widget.api.appointmentList(from: month.start, to: month.end)).items, month);
    } on BeautyException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<MoneyStats?>(
        future: _stats,
        builder: (context, snapshot) {
          final stats = snapshot.data;
          if (stats == null) return const SizedBox.shrink();
          final s = BeautyStrings.of(context);
          final claims = stats.payments.where((v) => v.paymentStatus == 'processing').length;
          final month = s['months'].split(' ')[CityTime.now().month - 1];
          return InkWell(
            key: const Key('more-money'),
            onTap: widget.open,
            child: SalonStats([
              SalonStat(s['awaitingCheck'], '$claims', warn: claims > 0, note: s.word('paymentWord', claims)),
              SalonStat(s['paidShort'], money(stats.paid), note: s['forMonth'].replaceFirst('{m}', month)),
            ]),
          );
        },
      );
}
