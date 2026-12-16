import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'strings.dart';

/// Ref 66: the specialist's ZANGAR Pro linking in full — identity header
/// with the connection pill, account rows from the real specialist record
/// (phone, linked state), the numbered "how linking works" note and a
/// refresh that re-reads the specialists list. The company name behind the
/// binding is not in the partner contract, so the row says «Эта компания»
/// instead of inventing a trade name; the portrait is initials (no photo
/// field exists).
class ProLinkScreen extends StatefulWidget {
  const ProLinkScreen({super.key, required this.api, required this.specialist});
  final OrdersApi api;
  final Specialist specialist;

  @override
  State<ProLinkScreen> createState() => _ProLinkScreenState();
}

class _ProLinkScreenState extends State<ProLinkScreen> {
  late Specialist _specialist = widget.specialist;
  bool _busy = false;

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final all = await widget.api.specialists();
      if (!mounted) return;
      for (final person in all) {
        if (person.id == _specialist.id) setState(() => _specialist = person);
      }
    } catch (_) {
      // keep the last known record; the button stays available
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts[0].substring(0, 1)}${parts[1].substring(0, 1)}'.toUpperCase();
  }

  Widget _row(Strings s, IconData icon, String label, Widget value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF7025EF), size: 22),
          const SizedBox(width: ZSpace.sm),
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Flexible(child: value),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final linked = _specialist.linked;
    final steps = [
      for (final line in s['linkHowBody'].split('\n'))
        line.replaceFirst(RegExp(r'^\d+\.\s*'), ''),
    ];
    return Scaffold(
      appBar: BizAppBar(title: Text(s['proLinkTitle'])),
      body: ListView(
          key: const Key('pro-link-screen'),
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
          children: [
            ZCard(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                    child: Text(
                      _initials(_specialist.name),
                      style: theme.textTheme.titleLarge?.copyWith(color: const Color(0xFF7025EF), fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _specialist.name,
                          key: const Key('pro-link-name'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        if (_specialist.specialtyFor(s.lang) != null)
                          Text(_specialist.specialtyFor(s.lang)!, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                        const SizedBox(height: ZSpace.xs),
                        Container(
                          key: const Key('pro-link-pill'),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: linked ? const Color(0xFFD9FBE7) : colors.skeleton,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                linked ? Icons.link : Icons.info_outline,
                                size: 14,
                                color: linked ? const Color(0xFF067647) : colors.muted,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  linked ? s['proConnected'] : s['notLinked'],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: linked ? const Color(0xFF067647) : colors.muted,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: ZSpace.md),
            ZCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s['linkStatusTitle'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: ZSpace.xs),
                  _row(
                    s,
                    Icons.call_outlined,
                    s['proPhoneLabel'],
                    Text(
                      _specialist.phone ?? '—',
                      key: const Key('pro-link-phone'),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
                  _row(
                    s,
                    Icons.smartphone_outlined,
                    s['proStatusLabel'],
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: linked ? const Color(0xFF22C55E) : colors.muted,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          linked ? s['proActive'] : s['notLinked'],
                          key: const Key('pro-link-status'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: linked ? const Color(0xFF067647) : colors.muted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
                  _row(
                    s,
                    Icons.link,
                    s['proBindLabel'],
                    Text(
                      linked ? s['proBindHere'] : '—',
                      key: const Key('pro-link-bind'),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: ZSpace.md),
            Container(
              padding: const EdgeInsets.all(ZSpace.md),
              decoration: BoxDecoration(
                color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.info_outline, color: Color(0xFF7025EF), size: 22),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(
                        child: Text(s['linkHowTitle'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                  const SizedBox(height: ZSpace.sm),
                  for (var i = 0; i < steps.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: ZSpace.sm),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            decoration: const BoxDecoration(color: Color(0xFF7025EF), shape: BoxShape.circle),
                            child: Center(
                              child: Text(
                                '${i + 1}',
                                style: theme.textTheme.bodySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                          const SizedBox(width: ZSpace.sm),
                          Expanded(child: Text(steps[i], style: theme.textTheme.bodyMedium)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: ZSpace.lg),
            FilledButton.icon(
              key: const Key('pro-link-refresh'),
              onPressed: _busy ? null : _refresh,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
              icon: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.refresh),
              label: Text(s['proLinkRefresh']),
            ),
          ],
        ),
    );
  }
}
