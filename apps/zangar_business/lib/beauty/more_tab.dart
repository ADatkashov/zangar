import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import '../shell/app_settings.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'alerts/notifications_screen.dart';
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
    Widget menu(String key, String title, String note, IconData icon, Widget screen) => ZV31ListRow(
        key: Key('more-$key'), leading: SalonIconTile(icon), title: s[title], subtitle: s[note], onTap: () => open(screen));
    return BeautyPage(
      title: s['navProfile'],
      actions: actions,
      // A short menu is built whole, so sign-out is always there to find.
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          // A salon that fails to load still leaves the menu and sign-out usable.
          _SalonCard(api: api),
          _Money(api: api, open: () => open(FinanceScreen(api: api))),
          SalonDivided([
            menu('services', 'services', 'mServices', Icons.content_cut, ServicesScreen(api: api, media: media)),
            menu('salon', 'salon', 'mSalon', Icons.storefront_outlined, SalonScreen(api: api, media: media)),
            menu('hours', 'hours', 'mHours', Icons.schedule, HoursScreen(api: api)),
            menu('finance', 'finance', 'mFinance', Icons.account_balance_wallet_outlined, FinanceScreen(api: api)),
            menu('analytics', 'analytics', 'mAnalytics', Icons.bar_chart, AnalyticsScreen(api: api)),
            menu('reviews', 'reviews', 'mReviews', Icons.star_outline, ReviewsScreen(api: api)),
            menu('promos', 'promos', 'mPromos', Icons.local_offer_outlined, PromoScreen(api: api)),
            menu('notifications', 'notifications', 'mNotifications', Icons.notifications_none,
                SalonNotificationsScreen(api: api)),
            menu('settings', 'settings', 'mSettings', Icons.settings_outlined,
                SettingsScreen(settings: settings, push: push, api: api)),
          ]),
          OutlinedButton(key: const Key('beauty-sign-out'), onPressed: onSignOut, child: Text(s['signOut'])),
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
          return InkWell(
            key: const Key('more-money'),
            onTap: widget.open,
            child: SalonStats([
              SalonStat(s['awaitingCheck'], '$claims', warn: claims > 0, note: s['toCheckCount']),
              SalonStat(s['paidForMonth'], money(stats.paid)),
            ]),
          );
        },
      );
}
