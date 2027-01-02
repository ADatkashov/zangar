import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import '../shell/app_settings.dart';
import 'alerts/push_section.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';

/// Theme and language of the app (shared with the other workspace), and salon push.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings, this.push, this.api});
  final PushService? push;

  /// The salon this account manages: its city goes with a marketing consent given here.
  final BeautyApi? api;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final t = Theme.of(context).textTheme;
    return BeautyPage(
      title: s['settings'],
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
          Text(s['theme'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: ThemeMode.system, label: Text(s['themeSystem'])),
              ButtonSegment(value: ThemeMode.light, label: Text(s['themeLight'])),
              ButtonSegment(value: ThemeMode.dark, label: Text(s['themeDark'])),
            ],
            selected: {settings.themeMode},
            onSelectionChanged: (v) => settings.setTheme(v.first),
          ),
          const SizedBox(height: ZSpace.lg),
          Text(s['language'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'kk', label: Text('Қазақша')),
              ButtonSegment(value: 'ru', label: Text('Русский')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {s.lang},
            onSelectionChanged: (v) => settings.setLanguage(v.first),
          ),
          if (push != null) BeautyPushSection(push: push!),
          // The marketing consent lives in the app's primary backend, not in the salon's push registration.
          if (AccountMarketingScreen.available()) ...[
            const SizedBox(height: ZSpace.lg),
            BizCard(
              child: ListTile(
                key: const Key('beauty-marketing'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.campaign_outlined),
                title: Text(marketingConsentTitle(s.lang)),
                subtitle: Text(marketingConsentSubtitle(s.lang)),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => AccountMarketingScreen.of(
                    PushService.active!,
                    languageCode: s.lang,
                    membership: api == null ? null : () async => MarketingMembership('beauty', (await api!.salon()).city),
                  ),
                )),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
