import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../service_details/strings_details.dart' show ratingLabel, reviewCountLabel;
import '../shell/scope.dart';
import '../ui/strings.dart';
import 'home_cards.dart';
import 'home_models.dart';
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

  void _favorite(String id, bool current) {
    toggleHomeFavorite(context, id, current: current);
    final d = _data!;
    setState(() => _data = HomeMasterProfile(
          master: d.master,
          experienceYears: d.experienceYears,
          partnerName: d.partnerName,
          services: [for (final c in d.services) c.id == id ? c.withFavorite(!current) : c],
        ));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return Scaffold(
      key: const Key('master-screen'),
      backgroundColor: c.page,
      body: LayoutBuilder(
        builder: (context, box) => ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth),
          child: Builder(builder: (context) {
            final u = context.hpx;
            return SafeArea(
              bottom: false,
              child: ListView(
                padding: EdgeInsets.fromLTRB(u(32), u(8), u(32), u(60)),
                children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    IconButton(tooltip: s['detailsBack'], onPressed: () => Navigator.of(context).maybePop(), icon: Icon(Icons.arrow_back_rounded, color: c.accent, size: u(52))),
                    if (_data != null)
                      V31Heart(key: const Key('master-favorite'), disc: false, favorite: _liked ?? _data!.master.favorite, label: s['homeFavorite'], onTap: _favoriteMaster),
                  ]),
                  ..._body(context, s, c, u),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, Strings s, ZHomeColors c, double Function(double) u) {
    final d = _data;
    if (d == null) {
      if (_error == null) return [Padding(padding: EdgeInsets.all(u(80)), child: const Center(child: CircularProgressIndicator()))];
      return [
        SizedBox(height: u(60)),
        Text(s['masterFailed'], textAlign: TextAlign.center, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink)),
        SizedBox(height: u(20)),
        Center(child: FilledButton(key: const Key('master-retry'), onPressed: _load, child: Text(s['retry']))),
      ];
    }
    final m = d.master.master;
    final photo = homePhoto(m.photoUrl, logicalWidth: 120);
    final muted = zHomeText(size: u(28), color: c.hint, height: 1.4);
    return [
      Center(
        child: ClipOval(
          child: SizedBox(width: u(220), height: u(220), child: photo ?? ColoredBox(color: c.tile, child: Icon(Icons.person_rounded, size: u(130), color: c.accent))),
        ),
      ),
      SizedBox(height: u(20)),
      Text(m.name, textAlign: TextAlign.center, style: zHomeText(size: u(44), weight: FontWeight.w800, color: c.ink, height: 1.2)),
      if (m.specialty != null) Text(m.specialty!, textAlign: TextAlign.center, style: muted),
      if (m.rating != null) Text('★ ${ratingLabel(s.lang, m.rating!)} · ${reviewCountLabel(s.lang, m.reviewCount)}', textAlign: TextAlign.center, style: zHomeText(size: u(30), weight: FontWeight.w700, color: c.ink)),
      if (m.verified) Text(s['masterVerified'], textAlign: TextAlign.center, style: zHomeText(size: u(28), weight: FontWeight.w700, color: c.accent)),
      if (d.experienceYears != null) Text(s['masterExperience'].replaceFirst('{years}', '${d.experienceYears}'), textAlign: TextAlign.center, style: muted),
      if (d.partnerName != null) Text(d.partnerName!, textAlign: TextAlign.center, style: muted),
      SizedBox(height: u(40)),
      ZSectionHeader(title: s['masterServices']),
      SizedBox(height: u(20)),
      if (d.services.isEmpty)
        Text(s['masterNoServices'], style: muted)
      else
        ZCardGrid(children: [for (final card in d.services) HomeServiceCard(key: Key('master-service-${card.id}'), card: card, onFavorite: () => _favorite(card.id, card.favorite))]),
    ];
  }
}
