import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/scope.dart';
import '../ui/strings.dart';
import 'restrictions.dart';
import 'scope.dart';
import 'support_appeals_screen.dart';
import 'support_create_screen.dart';
import 'support_faq_screen.dart';
import 'support_layout.dart';

export 'support_appeals_screen.dart';
export 'support_create_screen.dart';
export 'support_faq_screen.dart';

/// Support hub (ref 41): medallion, intro, and navigation cards to the create form,
/// the appeals list and the FAQ. Quick-contact tiles (call/WhatsApp/email) are absent:
/// no owner-supplied contact config exists — recorded, not faked.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ShellScope.of(context).support.load();
    });
  }

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Widget _navCard(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(u(24)),
        border: Border.all(color: c.cardBorder.withValues(alpha: 0.55)),
      ),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(u(24)),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(u(24)),
          child: Row(
            children: [
              Container(
                width: u(88),
                height: u(88),
                decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(28))),
                child: Icon(icon, size: u(50), color: c.accent),
              ),
              SizedBox(width: u(26)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.2),
                    ),
                    SizedBox(height: u(6)),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: zHomeText(size: u(28), color: c.hint, height: 1.3),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: u(44), color: c.hint),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: supportScale(context, (context) {
          final u = context.hpx;
          return Column(
            children: [
              supportHeader(context, s['support']),
              Expanded(
                child: ListView(
                  key: const Key('support'),
                  padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(48)),
                  children: [
                    if (restrictionsApi(CheckoutScope.of(context).api) case final api?) RestrictionSection(api: api),
                    Center(
                      child: Container(
                        width: u(170),
                        height: u(170),
                        decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(48))),
                        child: Icon(Icons.headset_mic_outlined, size: u(92), color: c.accent),
                      ),
                    ),
                    SizedBox(height: u(28)),
                    Text(
                      s['supportHubIntro'],
                      textAlign: TextAlign.center,
                      style: zHomeText(size: u(29), color: c.hint, height: 1.35),
                    ),
                    SizedBox(height: u(40)),
                    _navCard(
                      context,
                      key: const Key('support-create'),
                      icon: Icons.chat_bubble_outline_rounded,
                      title: s['supportCreateTitle'],
                      subtitle: s['supportCreateSub'],
                      onTap: () => _push(context, const SupportCreateScreen()),
                    ),
                    SizedBox(height: u(24)),
                    _navCard(
                      context,
                      key: const Key('support-appeals'),
                      icon: Icons.description_outlined,
                      title: s['supportMine'],
                      subtitle: s['supportAppealsSub'],
                      onTap: () => _push(context, const SupportAppealsScreen()),
                    ),
                    SizedBox(height: u(24)),
                    _navCard(
                      context,
                      key: const Key('support-faq'),
                      icon: Icons.help_outline_rounded,
                      title: s['supportFaqTitle'],
                      subtitle: s['supportFaqSub'],
                      onTap: () => _push(context, const SupportFaqScreen()),
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
