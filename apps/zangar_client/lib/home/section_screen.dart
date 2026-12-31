import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../shell/scope.dart';
import 'home_cards.dart';
import 'home_models.dart';
import 'v31_widgets.dart';
import '../account/account_widgets.dart' show AccountHeader;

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
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        final z = ZV31.of(context);
        return Scaffold(
          key: const Key('section-screen'),
          body: Column(children: [
            AccountHeader(title: widget.title, backLabel: s['back']),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                itemCount: _items.length + 1,
                itemBuilder: (context, row) {
                  if (row == _items.length) return _footer(s, z);
                  final card = _items[row];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: HomeServiceCard(key: Key('section-${card.id}'), card: card, onFavorite: () => _favorite(card)),
                  );
                },
              ),
            ),
          ]),
        );
      });

  Widget _footer(Strings s, ZV31 z) {
    final style = ZV31Text.body.copyWith(color: z.inkMuted);
    if (_loading) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    if (_error != null) {
      return Column(children: [
        Text(s['homeListFailed'], style: style),
        TextButton(key: const Key('section-retry'), onPressed: () => _more(retry: true), child: Text(s['retry'])),
      ]);
    }
    if (_items.isEmpty && !_hasMore) return Center(child: Text(s['homeListEmpty'], style: style));
    return const SizedBox.shrink();
  }
}
