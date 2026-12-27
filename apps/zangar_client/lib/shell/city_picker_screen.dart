import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import '../auth/auth_guard.dart';
import '../checkout/scope.dart';
import 'city_api.dart';
import 'scope.dart';

/// Photo-grid city selector (owner-selected variant): pick a city, then «Продолжить» saves it
/// server-side (`PUT /me/profile/city`) and pops it (see [openCityPicker]); «Выбрать позже» or back
/// leaves without saving. Tiles use gradients and landmark icons until licensed city
/// photography is supplied as server data; names always come from the server, localized.
/// The header skyline is drawn shapes (mountains, blocks, Kok Tobe), not a photograph.
Future<void> openCityPicker(BuildContext context) async {
  final api = CheckoutScope.of(context).api;
  final server = api is CitiesApi ? api as CitiesApi : const NotConnectedCitiesApi();
  final home = ShellScope.of(context).home;
  final cities = AuthGuard.isSignedIn(context) ? server : GuestCitiesApi(server);
  final picked = await Navigator.of(context).push<CityOption>(
    MaterialPageRoute<CityOption>(builder: (_) => CityPickerScreen(api: cities, lang: Strings.of(context).lang, currentSlug: home.citySlug)),
  );
  if (picked != null) await home.selectCity(picked);
}

/// Callers open it through [openCityPicker].
class CityPickerScreen extends StatefulWidget {
  const CityPickerScreen({super.key, required this.api, required this.lang, this.currentSlug});

  final CitiesApi api;
  final String lang;
  final String? currentSlug;

  @override
  State<CityPickerScreen> createState() => _CityPickerScreenState();
}

class _CityPickerScreenState extends State<CityPickerScreen> {
  List<CityOption>? _cities;
  Object? _error;
  String _query = '';
  String? _selectedSlug;
  bool _saving = false;
  bool _saveFailed = false;

  static const _icons = <String, IconData>{
    'almaty': Icons.landscape_outlined,
    'astana': Icons.account_balance_outlined,
    'shymkent': Icons.apartment_outlined,
    'aktobe': Icons.factory_outlined,
    'karaganda': Icons.terrain_outlined,
    'pavlodar': Icons.waves_outlined,
  };

  static const _gradients = <List<Color>>[
    [Color(0xFF7C4DFF), Color(0xFF4F46E5)],
    [Color(0xFF38BDF8), Color(0xFF2563EB)],
    [Color(0xFF34D399), Color(0xFF0D9488)],
    [Color(0xFFF59E0B), Color(0xFFEA580C)],
    [Color(0xFFF472B6), Color(0xFF9333EA)],
    [Color(0xFF60A5FA), Color(0xFF0891B2)],
  ];

  @override
  void initState() {
    super.initState();
    _selectedSlug = widget.currentSlug;
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final cities = await widget.api.cities(widget.lang);
      if (!mounted) return;
      setState(() => _cities = cities);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  void _choose(CityOption city) {
    if (_saving) return;
    setState(() {
      _selectedSlug = city.slug;
      _saveFailed = false;
    });
  }

  Future<void> _confirm() async {
    final slug = _selectedSlug;
    if (slug == null || _saving) return;
    if (slug == widget.currentSlug) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      await widget.api.setCity(slug);
      if (!mounted) return;
      Navigator.of(context).pop((_cities ?? const <CityOption>[]).firstWhere((c) => c.slug == slug));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
    }
  }

  void _leave() {
    if (!_saving) Navigator.of(context).pop();
  }

  List<CityOption> get _filtered {
    final all = _cities ?? const <CityOption>[];
    if (_query.isEmpty) return all;
    return [for (final c in all) if (c.name.toLowerCase().contains(_query) || c.slug.contains(_query)) c];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final h = ZHomeColors.of(context);
    return Scaffold(
      key: const Key('city-picker'),
      backgroundColor: h.page,
      body: SafeArea(
        child: Column(
          children: [
            _header(s, h),
            if (_cities != null && _currentCity() != null) _currentCard(s, h, _currentCity()!),
            if (_saveFailed)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Text(s['cityPickerSaveError'], key: const Key('city-set-error'), textAlign: TextAlign.center, style: zHomeText(size: 13.5, color: refDanger, height: 1.3)),
              ),
            if (_cities != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 8),
                child: Align(alignment: Alignment.centerLeft, child: Text(s['cityPopular'], style: zHomeText(size: 18, weight: FontWeight.w800, color: h.ink))),
              ),
            Expanded(child: _body(s, h)),
            _bottomBar(s, h),
          ],
        ),
      ),
    );
  }

  Widget _header(Strings s, ZHomeColors h) {
    return SizedBox(
      height: 292,
      child: Stack(
        children: [
          Positioned(left: 0, right: 0, bottom: 34, height: 150, child: CustomPaint(painter: _CityHeaderPainter(fade: h.page))),
          Positioned(
            top: 2,
            left: 4,
            child: IconButton(
              key: const Key('city-back'),
              onPressed: _leave,
              icon: Icon(Icons.arrow_back_rounded, size: 26, color: h.accent),
              tooltip: s['detailsBack'],
            ),
          ),
          Positioned(
            top: 16,
            left: 0,
            right: 0,
            child: Column(
              children: [
                SizedBox(height: 50, child: OverflowBox(maxHeight: 66, child: const ZangarGemMark(size: 66))),
                const SizedBox(height: 4),
                Text('ZANGAR', style: zHomeText(size: 26, weight: FontWeight.w800, color: h.logoText, letterSpacing: 0.5), textScaler: TextScaler.noScaling),
              ],
            ),
          ),
          Positioned(
            top: 112,
            left: 40,
            right: 40,
            child: Column(
              children: [
                Text(s['cityPickerTitle'], textAlign: TextAlign.center, style: zHomeText(size: 25, weight: FontWeight.w800, color: h.ink, height: 1.2)),
                const SizedBox(height: 10),
                Text(s['cityPickerBody'], textAlign: TextAlign.center, style: zHomeText(size: 14, weight: FontWeight.w500, color: h.ink, height: 1.3)),
              ],
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 0,
            child: TextField(
              key: const Key('city-search'),
              style: zHomeText(size: 15, color: h.ink),
              decoration: InputDecoration(
                hintText: s['citySearch'],
                hintStyle: zHomeText(size: 15, color: h.hint),
                prefixIcon: Icon(Icons.search_rounded, color: h.hint),
                filled: true,
                fillColor: h.card,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide(color: h.cardBorder)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide(color: h.cardBorder)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide(color: h.accent, width: 1.4)),
                contentPadding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(Strings s, ZHomeColors h) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              key: const Key('city-continue'),
              onTap: _saving ? null : _confirm,
              borderRadius: BorderRadius.circular(27),
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: refCtaGradient),
                  borderRadius: BorderRadius.circular(27),
                ),
                child: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Text(s['cityContinue'], style: zHomeText(size: 17, weight: FontWeight.w700, color: Colors.white)),
              ),
            ),
            TextButton(
              key: const Key('city-later'),
              onPressed: _saving ? null : _leave,
              style: TextButton.styleFrom(foregroundColor: h.accent),
              child: Text(s['cityLater'], style: zHomeText(size: 15, weight: FontWeight.w600, color: h.accent)),
            ),
          ],
        ),
      ),
    );
  }

  CityOption? _currentCity() {
    for (final c in _cities ?? const <CityOption>[]) {
      if (c.slug == widget.currentSlug) return c;
    }
    return null;
  }

  Widget _currentCard(Strings s, ZHomeColors h, CityOption city) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: InkWell(
        key: const Key('city-current'),
        onTap: _saving ? null : () => _choose(city),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: h.tile,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: h.accent, width: 1.4),
          ),
          child: Row(
            children: [
              Icon(Icons.location_on_rounded, size: 30, color: h.accent),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(city.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: 17, weight: FontWeight.w700, color: h.ink)),
                    Text(s['cityCurrent'], maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: 13, color: h.hint)),
                  ],
                ),
              ),
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: h.accent, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, size: 20, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(Strings s, ZHomeColors h) {
    if (_cities == null && _error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s['cityPickerError'], textAlign: TextAlign.center, style: zHomeText(size: 14.5, color: h.hint, height: 1.35)),
            const SizedBox(height: 16),
            FilledButton(key: const Key('city-retry'), onPressed: _load, child: Text(s['retry'])),
          ],
        ),
      );
    }
    if (_cities == null) {
      return const Center(child: CircularProgressIndicator(key: Key('city-loading')));
    }
    final items = _filtered;
    if (items.isEmpty) {
      return Center(child: Text(s['cityPickerEmpty'], key: const Key('city-empty'), style: zHomeText(size: 14.5, color: h.hint)));
    }
    return LayoutBuilder(builder: (context, box) {
      // Fixed 60dp tile height at any width so all rows fit under the pinned CTA (ref 30).
      final tileW = (box.maxWidth - 32 - 12) / 2;
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 8,
          childAspectRatio: tileW / 60,
        ),
        itemCount: items.length,
        itemBuilder: (context, i) => _tile(items[i], h),
      );
    });
  }

  Widget _tile(CityOption city, ZHomeColors h) {
    final selected = city.slug == _selectedSlug;
    final gradient = _gradients[city.slug.hashCode.abs() % _gradients.length];
    return Semantics(
      button: true,
      selected: selected,
      label: city.name,
      child: InkWell(
        key: ValueKey('city-${city.slug}'),
        onTap: _saving ? null : () => _choose(city),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: h.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? h.accent : h.cardBorder, width: selected ? 1.6 : 1.2),
          ),
          child: LayoutBuilder(builder: (context, box) {
            final thumbW = (box.maxWidth * 0.40).clamp(48.0, 78.0);
            return Row(
              children: [
                Container(
                  width: thumbW,
                  height: box.maxHeight,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: _saving && selected
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                        : Icon(_icons[city.slug] ?? Icons.location_city_outlined, size: 30, color: Colors.white70),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(city.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: 15, weight: FontWeight.w700, color: h.ink))),
              ],
            );
          }),
        ),
      ),
    );
  }
}

/// Blue mountain-and-city header band with the Kok Tobe tower at the right edge (drawn shapes).
class _CityHeaderPainter extends CustomPainter {
  const _CityHeaderPainter({required this.fade});

  final Color fade;

  Paint _fill(Color c) => Paint()
    ..style = PaintingStyle.fill
    ..color = c;

  void _poly(Canvas canvas, List<Offset> pts, Paint paint) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final base = size.height * 0.88;
    Offset o(double x, double y) => Offset(w * x, size.height * y);

    // Snowy range (peaks kept below the subtitle lines).
    _poly(canvas, [o(0, 0.80), o(0.18, 0.48), o(0.34, 0.70), o(0.52, 0.44), o(0.68, 0.72), o(0.84, 0.54), o(1, 0.74), o(1, 0.88), o(0, 0.88)], _fill(const Color(0xFFD3E0FA)));
    final snow = _fill(const Color(0xFFFFFFFF).withValues(alpha: 0.9));
    _poly(canvas, [o(0.18, 0.48), o(0.203, 0.57), o(0.158, 0.57)], snow);
    _poly(canvas, [o(0.52, 0.44), o(0.543, 0.53), o(0.498, 0.54)], snow);
    _poly(canvas, [o(0.84, 0.54), o(0.861, 0.62), o(0.819, 0.62)], snow);

    // City blocks (fixed rhythm).
    const blocks = <(double, double, double)>[
      (0.012, 0.040, 0.20),
      (0.058, 0.030, 0.13),
      (0.094, 0.046, 0.26),
      (0.148, 0.034, 0.16),
      (0.188, 0.052, 0.30),
      (0.248, 0.038, 0.18),
      (0.292, 0.044, 0.22),
      (0.344, 0.032, 0.14),
      (0.382, 0.048, 0.24),
      (0.438, 0.036, 0.16),
      (0.480, 0.042, 0.20),
      (0.660, 0.038, 0.15),
      (0.704, 0.046, 0.21),
      (0.806, 0.034, 0.13),
    ];
    for (var i = 0; i < blocks.length; i++) {
      final (left, bw, bh) = blocks[i];
      final paint = _fill(i.isEven ? const Color(0xFF93A7DC) : const Color(0xFF7F97D0));
      canvas.drawRect(Rect.fromLTWH(w * left, base - size.height * bh, w * bw, size.height * bh), paint);
    }

    // Kok Tobe tower at the far right edge (clear of the centered subtitle).
    final tower = _fill(const Color(0xFF6E84C6));
    _poly(canvas, [o(0.931, 0.88), o(0.935, 0.34), o(0.941, 0.34), o(0.945, 0.88)], tower);
    canvas.drawCircle(o(0.938, 0.335), 4.5, tower);
    canvas.drawLine(o(0.938, 0.33), o(0.938, 0.08), Paint()..color = const Color(0xFF6E84C6)..strokeWidth = 2);
    canvas.drawRect(Rect.fromLTWH(w * 0.921, size.height * 0.845, w * 0.034, size.height * 0.04), tower);

    // Muted green tree line.
    _poly(canvas, [o(0, 0.94), o(0.3, 0.90), o(0.6, 0.935), o(1, 0.905), o(1, 1), o(0, 1)], _fill(const Color(0xFF9DB89A).withValues(alpha: 0.75)));

    // Fade into the page background at the bottom edge.
    final fadePaint = Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [fade.withValues(alpha: 0), fade]).createShader(Rect.fromLTWH(0, size.height * 0.55, w, size.height * 0.45));
    canvas.drawRect(Rect.fromLTWH(0, size.height * 0.55, w, size.height * 0.45), fadePaint);
  }

  @override
  bool shouldRepaint(covariant _CityHeaderPainter oldDelegate) => oldDelegate.fade != fade;
}
