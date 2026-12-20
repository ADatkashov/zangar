import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_map_screen.dart';
import 'pro_chrome.dart';
import 'job_status.dart' show statusLabel;
import 'strings.dart';
import 'job_progress.dart';
import 'job_action_widgets.dart';

/// Refs 22/28/30/32: action confirmations as full screens (were AlertDialogs).
/// The screen performs the action itself and pops the server result back to the job
/// screen, which applies it through the same outcome handling as inline actions.
/// Documented gaps vs the mocks: no service category or price on ProJob (accept card),
/// no slot end time (start-only values), no route distance here (the route screen
/// computes it from the device location), no chat button (no consumer↔Pro chat),
/// and the van illustrations are icon placeholders (no licensed illustration asset).
class JobActionScreen extends StatefulWidget {
  const JobActionScreen({
    super.key,
    required this.api,
    required this.job,
    required this.action,
    this.onDecline,
    this.onCall,
    this.onDirections,
  });
  final JobsApi api;
  final Job job;
  final JobAction action;
  final VoidCallback? onDecline;
  final VoidCallback? onCall;
  final Future<void> Function()? onDirections;

  @override
  State<JobActionScreen> createState() => _ConfirmActionScreenState();
}

class _ConfirmActionScreenState extends State<JobActionScreen> {
  bool _busy = false;

  Future<void> _confirm() async {
    if (_busy) {
      return; // one request at a time: a double tap must not send twice
    }
    setState(() => _busy = true);
    try {
      final result = await widget.api.act(widget.job.id, widget.action);
      if (!mounted) return;
      Navigator.pop(context, result);
    } on JobsApiException catch (e) {
      if (!mounted) return;
      Navigator.pop(context, e);
    } catch (_) {
      if (!mounted) return;
      Navigator.pop(context, const JobsApiException(0, 'offline'));
    }
  }

  void _openMap() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => JobMapScreen(
        job: widget.job,
        onDirections: widget.onDirections ?? () {},
        onCall: widget.onCall,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final job = widget.job;
    final (
      String title,
      String? subtitle,
      IconData confirmIcon,
      String confirmLabel,
    ) = switch (widget.action) {
      JobAction.accept => (
        s['assignedTitle'],
        s['assignedBody'],
        Icons.check,
        s['accept'],
      ),
      JobAction.depart => (
        s['departScreenTitle'],
        s['departQuestion'],
        Icons.play_arrow,
        s['departConfirmButton'],
      ),
      JobAction.arrive => (
        s['arriveScreenTitle'],
        null,
        Icons.location_on_outlined,
        s['arriveConfirmButton'],
      ),
      JobAction.start => (
        s['startScreenTitle'],
        null,
        Icons.play_arrow,
        s['startConfirmButton'],
      ),
      _ => (s['confirm'], null, Icons.check, s['confirm']),
    };
    final orderTitle = job.orderNumber == null
        ? job.serviceTitle
        : s['orderNumberTitle'].replaceAll('{n}', job.orderNumber!);

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.action == JobAction.accept) ...[
          actionTile(context, Icons.plumbing),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.action == JobAction.accept)
                Text(orderTitle, style: t.bodyMedium?.copyWith(color: z.muted)),
              Text(
                widget.action == JobAction.accept
                    ? job.serviceTitle
                    : orderTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: z.ink,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ProStatusPill(status: job.status, label: statusLabel(s, job.status)),
      ],
    );

    Widget mapIconButton(Key key) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      return InkWell(
        key: key,
        borderRadius: BorderRadius.circular(12),
        onTap: _openMap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: ProPalette.tile(dark),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(Icons.map_outlined, color: z.primary, size: 22),
        ),
      );
    }

    Widget mapChip(Key key, IconData icon, String label) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      return InkWell(
        key: key,
        borderRadius: BorderRadius.circular(12),
        onTap: _openMap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: ProPalette.tile(dark),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: z.primary, size: 18),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: z.primary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget clientRow() {
      final dark = Theme.of(context).brightness == Brightness.dark;
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          children: [
            Icon(Icons.person_outline, color: z.primary, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s['customer'],
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: z.ink,
                      height: 1.25,
                    ),
                  ),
                  Text(job.customerName!, style: t.bodyLarge),
                ],
              ),
            ),
            if (widget.onCall != null)
              InkWell(
                key: const Key('confirm-call'),
                borderRadius: BorderRadius.circular(14),
                onTap: widget.onCall,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ProPalette.tile(dark),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.call_outlined, color: z.primary, size: 24),
                ),
              ),
          ],
        ),
      );
    }

    final children = <Widget>[];
    if (subtitle != null) {
      children.add(
        Text(
          subtitle,
          style: widget.action == JobAction.depart
              ? t.bodyLarge?.copyWith(fontSize: 17)
              : t.bodyMedium?.copyWith(color: z.muted),
          textAlign: widget.action == JobAction.depart
              ? TextAlign.center
              : TextAlign.start,
        ),
      );
      children.add(const SizedBox(height: ZSpace.md));
    }
    if (widget.action == JobAction.depart) {
      children.add(
        actionIllustration(context, Icons.directions_car, Icons.location_on),
      );
      children.add(const SizedBox(height: ZSpace.md));
    }
    if (widget.action == JobAction.arrive) {
      children.add(
        actionIllustration(context, Icons.directions_car, Icons.flag),
      );
      children.add(const SizedBox(height: ZSpace.md));
    }

    Widget card(List<Widget> cardChildren) => ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: cardChildren,
      ),
    );
    Widget hairline() =>
        Divider(height: 17, color: z.outline.withValues(alpha: 0.55));

    if (widget.action == JobAction.accept) {
      final facts = <Widget>[
        header,
        hairline(),
        actionFact(
          context,
          Icons.location_on_outlined,
          s['clientAddressLabel'],
          job.address,
          trailing: Icon(Icons.chevron_right, color: z.muted, size: 24),
        ),
        actionFact(
          context,
          Icons.calendar_today_outlined,
          s['dateAndTime'],
          formatSlotRange(s.lang, job.slot, job.slotEnd),
        ),
        // No price field exists on ProJob: the mock's «от … ₸» pill is omitted, not invented.
        if (job.note != null && job.note!.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.description_outlined, color: z.primary, size: 26),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['clientComment'],
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: z.ink,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: z.skeleton.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(job.note!, style: t.bodyMedium),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ];
      children.add(card(facts));
    } else if (widget.action == JobAction.start) {
      children.add(
        card([
          header,
          const SizedBox(height: ZSpace.sm),
          JobProgress(status: job.status, strings: s),
        ]),
      );
      children.add(const SizedBox(height: ZSpace.md));
      children.add(
        card([
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              actionTile(context, Icons.handyman_outlined),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['taskTitle'],
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: z.ink,
                        height: 1.25,
                      ),
                    ),
                    if (job.note != null && job.note!.trim().isNotEmpty)
                      Text(job.note!, style: t.bodyLarge),
                  ],
                ),
              ),
            ],
          ),
          actionFact(
            context,
            Icons.location_on_outlined,
            s['clientAddressLabel'],
            job.address,
            trailing: mapChip(
              const Key('confirm-open-map'),
              Icons.navigation_outlined,
              s['onMap'],
            ),
          ),
          if (job.customerName != null) clientRow(),
          actionFact(
            context,
            Icons.calendar_today_outlined,
            s['plannedTime'],
            formatSlotRange(s.lang, job.slot, job.slotEnd),
          ),
          // The single note field already appears as the task text above;
          // the mock's separate «Примечание клиента» block is not duplicated.
        ]),
      );
    } else {
      // Depart / arrive share address + planned-time facts (refs 28/30).
      final facts = <Widget>[
        header,
        hairline(),
        actionFact(
          context,
          Icons.location_on_outlined,
          s['clientAddressLabel'],
          job.address,
          trailing: widget.action == JobAction.arrive
              ? mapIconButton(const Key('confirm-open-map'))
              : null,
        ),
        actionFact(
          context,
          Icons.calendar_today_outlined,
          s['plannedTime'],
          formatSlotRange(s.lang, job.slot, job.slotEnd),
        ),
        if (widget.action == JobAction.depart)
          actionFact(
            context,
            Icons.route_outlined,
            s['distanceAndTime'],
            '',
            trailing: mapChip(
              const Key('confirm-open-route'),
              Icons.map_outlined,
              s['openRoute'],
            ),
          ),
        if (widget.action == JobAction.arrive && job.customerName != null)
          clientRow(),
      ];
      children.add(card(facts));
    }

    // Buttons are pinned below the scrollable card (as on the estimate editor):
    // at 200% text / small heights the confirm action must stay reachable.
    final bottomButtons = <Widget>[
      actionPrimaryButton(
        _busy,
        _confirm,
        context,
        const Key('action-confirm'),
        confirmIcon,
        confirmLabel,
      ),
      if (widget.action == JobAction.accept) ...[
        const SizedBox(height: ZSpace.sm),
        OutlinedButton(
          key: const Key('confirm-decline-open'),
          onPressed: _busy
              ? null
              : () {
                  Navigator.pop(context);
                  widget.onDecline?.call();
                },
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            foregroundColor: z.primary,
            side: BorderSide(color: z.primary.withValues(alpha: 0.5)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(s['decline']),
        ),
      ] else if (widget.action == JobAction.arrive) ...[
        const SizedBox(height: ZSpace.sm),
        actionCancelButton(
          _busy,
          context,
          const Key('confirm-cancel'),
          s['stillEnRoute'],
        ),
      ] else if (widget.action == JobAction.depart) ...[
        const SizedBox(height: ZSpace.sm),
        actionCancelButton(
          _busy,
          context,
          const Key('confirm-cancel'),
          s['cancelAction'],
        ),
      ],
    ];

    return Scaffold(
      appBar: proSubAppBar(context, title),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: children,
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: bottomButtons,
          ),
        ),
      ),
    );
  }
}
