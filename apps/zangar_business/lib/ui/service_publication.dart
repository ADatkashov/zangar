import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'service_form_screen.dart';
import 'service_details_screen.dart';
import 'price_format.dart';
import 'strings.dart';
import 'v31_work_theme.dart';

/// Shows the publication confirmation for a service the server just created.
Future<void> showServicePublished(
  BuildContext context,
  ServicesApi api,
  OfferService offer,
) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ServicePublishedScreen(api: api, offer: offer),
    ),
  );
}

/// Confirmation shown right after the server creates a service, instead of
/// silently returning to the list. The card is the server row, not local input.
class ServicePublishedScreen extends StatefulWidget {
  const ServicePublishedScreen({
    super.key,
    required this.api,
    required this.offer,
  });
  final ServicesApi api;
  final OfferService offer;

  @override
  State<ServicePublishedScreen> createState() => _ServicePublishedScreenState();
}

class _ServicePublishedScreenState extends State<ServicePublishedScreen> {
  bool _busy = false;

  Future<void> _view() async {
    if (_busy) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ServiceDetailsScreen(api: widget.api, offer: widget.offer)),
    );
  }

  Future<void> _addAnother() async {
    if (_busy) return;
    setState(() => _busy = true);
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => ServiceFormScreen(api: widget.api)),
    );
  }

  @override
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _page));

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final offer = widget.offer;
    // Server-side moderation may hold a new offer back: never claim it passed the check then.
    final pending = offer.awaitsModeration;
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          key: const Key('svc-published'),
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(),
                    Center(
                      child: Container(
                        key: const Key('svc-published-badge'),
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(color: z.primarySoft, shape: BoxShape.circle),
                        child: Icon(Icons.check_circle_outline, size: 40, color: z.primary),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      s[pending ? 'svcModerationTitle' : 'svcPublishedSuccessTitle'],
                      key: const Key('svc-published-title'),
                      textAlign: TextAlign.center,
                      style: ZV31Text.section.copyWith(color: z.ink),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      s[pending ? 'svcModerationNamed' : 'svcPublishedNamed'].replaceAll('{title}', offer.title),
                      textAlign: TextAlign.center,
                      style: ZV31Text.body.copyWith(color: z.inkMuted),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      offer.title,
                      key: const Key('svc-published-offer'),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ZV31Text.captionStrong.copyWith(color: z.ink),
                    ),
                    Text(
                      formatPrice(offer.priceFrom),
                      key: const Key('svc-published-price'),
                      textAlign: TextAlign.center,
                      style: ZV31Text.caption.copyWith(color: z.inkMuted),
                    ),
                    const Spacer(),
                    const SizedBox(height: 24),
                    FilledButton(key: const Key('svc-published-view'), onPressed: _busy ? null : _view, child: Text(s['svcViewService'])),
                    const SizedBox(height: 8),
                    OutlinedButton(key: const Key('svc-published-add'), onPressed: _busy ? null : _addAnother, child: Text(s['svcAddAnother'])),
                    const SizedBox(height: 8),
                    TextButton(
                      key: const Key('svc-published-done'),
                      onPressed: _busy ? null : () => Navigator.of(context).pop(),
                      child: Text(s['svcBackToServices']),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
