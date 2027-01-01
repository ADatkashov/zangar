import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountTheme;
import '../auth/auth_guard.dart';
import '../checkout/checkout_widgets.dart' show CheckoutAppBar;
import '../shell/scope.dart';
import '../ui/strings.dart';
import 'home_cards.dart';
import 'home_models.dart';
import 'master_profile_card.dart';
import 'v31_widgets.dart' show V31Heart;

Future<void> openMaster(BuildContext context, String masterId) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MasterScreen(masterId: masterId)));

/// A master's public profile and the services they perform. Everything comes from `GET /me/catalog/masters/{id}`.
class MasterScreen extends StatefulWidget {
  const MasterScreen({super.key, required this.masterId});
  final String masterId;

  @override
  State<MasterScreen> createState() => _MasterScreenState();
}

class _MasterScreenState extends State<MasterScreen> {
  HomeMasterProfile? _data;
  Object? _error;
  String? _lang;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Strings.of(context).lang;
    if (_lang != lang) {
      _lang = lang;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    final mine = ++_generation;
    setState(() => _error = null);
    try {
      final read = ShellScope.of(context).home.master(widget.masterId, lang: _lang!);
      if (read == null) throw StateError('master profiles are not connected');
      final d = await read;
      if (mounted && mine == _generation) setState(() => _data = d);
    } on Object catch (e) {
      if (mounted && mine == _generation) setState(() => _error = e);
    }
  }

  bool? _liked; // the tap not yet reflected in the loaded profile

  void _favoriteMaster() => AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () async {
        ZHaptics.selection();
        final master = _data!.master;
        final next = !(_liked ?? master.favorite);
        setState(() => _liked = next);
        final saved = await ShellScope.of(context).home.setMasterFavorite(master.master.id, next);
        if (!mounted || saved) return;
        setState(() => _liked = !next);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['homeFavoriteFailed'])));
      });

  @override
  Widget build(BuildContext context) => AccountTheme(builder: _screen);

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Scaffold(
      key: const Key('master-screen'),
      backgroundColor: z.bg,
      body: Column(children: [
        Stack(alignment: Alignment.bottomRight, children: [
          CheckoutAppBar(title: s['masterTitle']),
          // Not on the frame: the master can be saved from here.
          if (_data != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8, bottom: 4),
              child: V31Heart(key: const Key('master-favorite'), disc: false, favorite: _liked ?? _data!.master.favorite, label: s['homeFavorite'], onTap: _favoriteMaster),
            ),
        ]),
        Expanded(child: _body(context, s, z)),
      ]),
    );
  }

  Widget _body(BuildContext context, Strings s, ZV31 z) {
    final d = _data;
    if (d == null) {
      if (_error == null) return const Center(child: CircularProgressIndicator());
      return Center(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ZV31State.error(title: s['masterFailed']),
            ZV31Button(key: const Key('master-retry'), label: s['retry'], medium: true, expand: false, onPressed: _load),
          ]),
        ),
      );
    }
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
      MasterProfileCard(data: d),
      const SizedBox(height: 16),
      ZV31SectionHeader(title: s['masterServices']),
      const SizedBox(height: 8),
      if (d.services.isEmpty)
        Text(s['masterNoServices'], style: ZV31Text.body.copyWith(color: z.inkMuted))
      else
        LayoutBuilder(builder: (context, box) {
          final width = (box.maxWidth - 14) / 2;
          return Wrap(spacing: 14, runSpacing: 14, children: [
            for (final card in d.services) SizedBox(width: width, child: HomeServiceCard(key: Key('master-service-${card.id}'), card: card, carousel: true)),
          ]);
        }),
    ]);
  }
}
