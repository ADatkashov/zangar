import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'job_info_card.dart';
import 'job_map_screen.dart';
import 'job_maps.dart';
import 'pro_chrome.dart';
import 'job_status.dart' show statusLabel;
import 'strings.dart';
import 'job_progress.dart';
import 'job_action_widgets.dart';
import 'trip_illustration.dart';

/// Refs 22/28/30/32: action confirmations as full screens (were AlertDialogs).
/// The screen performs the action itself and pops the server result back to the job
/// screen, which applies it through the same outcome handling as inline actions.
/// Documented gaps vs the mocks: no service category or price on ProJob (accept card),
/// no slot end time (start-only values), no route distance here (the route screen
/// computes it from the device location), no chat button (no consumer↔Pro chat),
/// and the van scenes are code-drawn art (trip_illustration.dart), not the mock's photo-like render.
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
        onDirections: widget.onDirections ?? () => openJobMap(context, widget.job),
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
                  fontFamily: zV31FontFamily,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: z.ink,
                  height: 1.25,
                ),
              ),
              if (widget.action != JobAction.accept && job.orderNumber != null)
                Text(job.serviceTitle, style: t.bodyMedium?.copyWith(color: z.ink)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ProStatusPill(status: job.status, label: statusLabel(s, job.status)),
      ],
    );

    Widget clientRow() => ActionClientRow(name: job.customerName!, onCall: widget.onCall);

    final children = <Widget>[];
    if (subtitle != null) {
      children.add(
        Text(
          subtitle,
          style: widget.action == JobAction.depart
              ? t.bodyLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w600)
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
        const TripIllustration(arrival: false),
      );
      children.add(const SizedBox(height: ZSpace.md));
    }
    if (widget.action == JobAction.arrive) {
      children.add(
        const TripIllustration(arrival: true),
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
        Divider(height: 9, color: z.outline.withValues(alpha: 0.55));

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
          hairline(),
          actionFact(
            context,
            Icons.location_on_outlined,
            s['clientAddressLabel'],
            job.address,
            trailing: JobMapChip(key: const Key('confirm-open-map'), icon: Icons.navigation_outlined, label: s['onMap'], onTap: _openMap),
          ),
          if (job.customerName != null) ...[hairline(), clientRow()],
          hairline(),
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
              ? ActionMapButton(key: const Key('confirm-open-map'), onTap: _openMap)
              : null,
        ),
        hairline(),
        actionFact(
          context,
          Icons.calendar_today_outlined,
          s['plannedTime'],
          formatSlotRange(s.lang, job.slot, job.slotEnd),
        ),
        if (widget.action == JobAction.depart) ...[
          hairline(),
          actionFact(
            context,
            Icons.route_outlined,
            s['distanceAndTime'],
            '',
            trailing: JobMapChip(key: const Key('confirm-open-route'), icon: Icons.map_outlined, label: s['openRoute'], onTap: _openMap),
          ),
        ],
        if (widget.action == JobAction.arrive && job.customerName != null) ...[hairline(), clientRow()],
      ];
      children.add(card(facts));
    }

    children.addAll(_mapButtons(job));

    // Buttons are pinned below the scrollable card (as on the estimate editor):
    // at 200% text / small heights the confirm action must stay reachable.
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
            children: _bottomButtons(context, s, z, confirmIcon, confirmLabel),
          ),
        ),
      ),
    );
  }

  /// Start/arrive happen on site: only the point is offered there.
  List<Widget> _mapButtons(Job job) => [
    const SizedBox(height: ZSpace.sm),
    JobMapButtons(job: job, showRoute: widget.action == JobAction.accept || widget.action == JobAction.depart),
  ];


  List<Widget> _bottomButtons(BuildContext context, Strings s, ZangarColors z, IconData confirmIcon, String confirmLabel) {
    return <Widget>[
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
  }
}
