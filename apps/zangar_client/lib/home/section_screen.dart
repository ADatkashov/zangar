import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../shell/scope.dart';
import 'home_cards.dart';
import 'home_models.dart';

Future<void> openHomeSection(BuildContext context, String section, String title) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HomeSectionScreen(section: section, title: title)));

/// One Home block in full ("All"), loaded page by page as the list is scrolled.
class HomeSectionScreen extends StatefulWidget {
  const HomeSectionScreen({super.key, required this.section, required this.title});
  final String section;
  final String title;

  @override
  State<HomeSectionScreen> createState() => _HomeSectionScreenState();
}

class _HomeSectionScreenState extends State<HomeSectionScreen> {
  final _scroll = ScrollController();
  final _items = <HomeCard>[];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) _more();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _more());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _more({bool retry = false}) async {
    if (!mounted || _loading || !_hasMore || (_error != null && !retry)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final read = ShellScope.of(context).home.section(widget.section, lang: Strings.of(context).lang, page: _page);
      if (read == null) throw StateError('section pages are not connected');
      final p = await read;
      if (!mounted) return;
      setState(() {
        _items.addAll(p.items.where((c) => _items.every((have) => have.id != c.id)));
        _hasMore = p.hasMore;
        _page++;
        _loading = false;
      });
      // A first page shorter than the screen never scrolls, so ask on.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients && _scroll.position.maxScrollExtent == 0) _more();
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  void _favorite(HomeCard card) {
    toggleHomeFavorite(context, card.id, current: card.favorite);
    final home = ShellScope.of(context).home;
    final now = home.favoriteOverride(card.id);
    if (now != null) setState(() => _items[_items.indexWhere((c) => c.id == card.id)] = card.withFavorite(now));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return Scaffold(
      key: const Key('section-screen'),
      backgroundColor: c.page,
      appBar: AppBar(backgroundColor: c.page, title: Text(widget.title)),
      body: LayoutBuilder(
        builder: (context, box) => ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth),
          child: Builder(builder: (context) {
            final u = context.hpx;
            final rows = (_items.length + 1) ~/ 2;
            return ListView.builder(
              controller: _scroll,
              padding: EdgeInsets.fromLTRB(u(32), u(16), u(32), u(60)),
              itemCount: rows + 1,
              itemBuilder: (context, row) {
                if (row == rows) return _footer(s, c, u);
                return Padding(
                  padding: EdgeInsets.only(bottom: u(26)),
                  child: ZCardGrid(children: [
                    for (final card in _items.skip(row * 2).take(2)) HomeServiceCard(key: Key('section-${card.id}'), card: card, onFavorite: () => _favorite(card)),
                  ]),
                );
              },
            );
          }),
        ),
      ),
    );
  }

  Widget _footer(Strings s, ZHomeColors c, double Function(double) u) {
    if (_loading) return Padding(padding: EdgeInsets.all(u(40)), child: const Center(child: CircularProgressIndicator()));
    if (_error != null) {
      return Column(children: [
        Text(s['homeListFailed'], style: zHomeText(size: u(28), color: c.hint)),
        TextButton(key: const Key('section-retry'), onPressed: () => _more(retry: true), child: Text(s['retry'])),
      ]);
    }
    if (_items.isEmpty && !_hasMore) return Center(child: Text(s['homeListEmpty'], style: zHomeText(size: u(28), color: c.hint)));
    return const SizedBox.shrink();
  }
}
